/* Deadzone · features/melee-plus.js
 * SOCO / FACA valem em todos os modos (antes só acertava os bots do Battle Royale):
 *  - Contra Squad e Duelo (bots e jogadores), Battle Royale online (jogadores),
 *  - bonecos da Sala de Treino e jogadores da Vila de Treino.
 */
(function () {
  if (typeof melee !== 'function') return;
  const _m = melee;
  melee = function () {
    const before = ml; _m.apply(this, arguments); if (ml === before || ml < .3) return; // não deu o golpe (já estava golpeando)
    try {
      const k = mlK === 1, rg = k ? 2.3 : 1.9, dm = k ? 55 : 18, a = pl.rotation.y, fx = Math.sin(a), fz = Math.cos(a);
      const inFront = e => { const dx = e.x - P.x, dz = e.z - P.z, d = Math.hypot(dx, dz); return d < rg && (dx * fx + dz * fz) / (d || 1) > .35; };
      let hit = 0;
      // modos de equipe e online
      try { if (typeof enemies === 'function') for (const e of enemies()) { if (e.dead || !inFront(e)) continue; const h0 = e.hp > 0 ? e.hp : 100; sqDmg(e, dm); hitFx(e.x, (e.py || TERH(e.x, e.z)) + 1.3, e.z, dm, 0, h0 <= dm); hit = 1; } } catch (er) { }
      // treino: bonecos e jogadores da Vila
      for (const x of (window.DZXT || [])) { const e = x.ref; if (e.dead || !inFront(e)) continue;
        if (x.dummy) { e.hp -= dm; const kill = e.hp <= 0; hitFx(e.x, TERH(e.x, e.z) + 1.3, e.z, dm, 0, kill); if (kill) { e.dead = 1; e.ft = performance.now() + 1800; } hit = 1; }
        else if (x.net && window.dzTrnNet && dzTrnNet.hit) { dzTrnNet.hit(e, dm, 0); hitFx(e.x, (e.dy || TERH(e.x, e.z)) + 1.3, e.z, dm, 0, 0); hit = 1; } }
      if (hit) say(k ? 'Facada!' : 'Soco!', .6);
    } catch (e) { }
  };
})();
