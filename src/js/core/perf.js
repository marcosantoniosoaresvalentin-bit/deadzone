/* Deadzone · core/perf.js
 * DESEMPENHO e CONFIGURAÇÕES GRÁFICAS
 *  - Qualidade gráfica: Baixa / Média / Alta / Ultra (resolução, sombras suaves, reflexos, grama)
 *  - Distância de renderização: Curta / Média / Longa / Máxima (limite de visão + some o que está longe)
 *  - Sombras: ligadas/desligadas · Limite de FPS: 30 / 60 · Mostrar FPS
 *  - Objetos parados (prédios, ruas, muros) ficam "congelados": o celular não recalcula a posição deles a cada quadro
 */
(function () {
  const QN = ['Baixa', 'Média', 'Alta', 'Ultra'], RDN = ['Curta', 'Média', 'Longa', 'Máxima'], RDM = [190, 300, 450, 650];
  const touch = ('ontouchstart' in window) || navigator.maxTouchPoints > 0;
  if (CFG.q == null) CFG.q = touch ? 1 : 2;
  if (CFG.rd == null) CFG.rd = touch ? 1 : 2;
  if (CFG.sh == null) CFG.sh = touch ? 0 : 1;
  if (!CFG.shM) { CFG.shM = 1; if (touch) CFG.sh = 0; try { saveCfg(); } catch (e) { } } // 3.37.1: no celular as sombras começam desligadas (pesavam e tremiam)
  if (CFG.fps == null) CFG.fps = touch ? 1 : 0;   // 0 = 60 FPS, 1 = 30 FPS (economiza bateria e não esquenta)
  if (CFG.showFps == null) CFG.showFps = 0;
  if (!CFG.f60) { CFG.f60 = 1; CFG.fps = 0; try { saveCfg(); } catch (e) { } } // 3.56.2: o celular vinha travado em 30 FPS; agora o padrão é 60 (dá para voltar para 30 nas configurações)
  // 3.44: celulares fracos (pouca memória / poucos núcleos) começam e ficam no preset mais leve; os demais, no Médio (uma vez só)
  if (!CFG.pf) { CFG.pf = 1; if (touch) { const mem = navigator.deviceMemory || 4, cores = navigator.hardwareConcurrency || 4; if (mem <= 4 || cores <= 6) CFG.q = 0; else if ((CFG.q | 0) > 1) CFG.q = 1; CFG.fps = 1; } try { saveCfg(); } catch (e) { } }
  const q = () => Math.max(0, Math.min(3, CFG.q | 0));
  window.DZRD = () => Math.round([150, 210, 320, 480][q()] * (window.__rdK || 1));

  // ---------- qualidade ----------
  window.applyQ = function () {
    const Q = q(), dpr = devicePixelRatio || 1, pr = (touch ? [Math.min(dpr, .8), Math.min(dpr, 1), Math.min(dpr, 1.2), Math.min(dpr, 1.5)] : [Math.min(dpr, .85), Math.min(dpr, 1.1), Math.min(dpr, 1.4), Math.min(dpr, 2)])[Q]; // celular: resolução menor por nível (a placa de vídeo do celular não aguenta 2x)
    try { if (typeof DYN !== 'undefined') { DYN.base = pr; DYN.k = 1; } } catch (e) { }
    ren.setPixelRatio(pr); try { rs(); } catch (e) { }
    sun.castShadow = !!CFG.sh;
    try { const tm = window.DZTERMAT, low = Q === 0; if (tm && !!(tm.defines && 'DZ_LOW' in tm.defines) !== low) { tm.defines = tm.defines || {}; if (low) tm.defines.DZ_LOW = ''; else delete tm.defines.DZ_LOW; tm.needsUpdate = true; } } catch (e) { }
    try { window.DZR && DZR.applyQ && DZR.envTex !== undefined && DZR.applyQ(Math.min(2, Q)); } catch (e) { }
    if (CFG.sh) { const ms = [512, 1024, 2048, 2048][Q]; if (sun.shadow.mapSize.x !== ms) { sun.shadow.mapSize.set(ms, ms); if (sun.shadow.map) { sun.shadow.map.dispose(); sun.shadow.map = null; } } }
    applyRD();
  };
  // ---------- distância de renderização ----------
  function applyRD() { const far = DZRD(); window.__dzFar = far; if (!(mode === 'plane' || mode === 'sky' || mode === 'chute')) { cam.far = far; sc.fog.near = far * .3; sc.fog.far = far * .92; cam.updateProjectionMatrix(); } cullNow(); }

  // ---------- painel ----------
  function row(id, label) { const r = document.createElement('div'); r.className = 'row'; r.innerHTML = '<span>' + label + '</span><button id="' + id + '"></button>'; return r; }
  const qRow = $('cQ') && $('cQ').closest('.row');
  if (qRow && !$('cSh')) {
    const sub = document.createElement('p'); sub.className = 'sm'; sub.id = 'cGfxH'; sub.style.margin = '6px 0 0'; sub.innerHTML = '<b>Gráficos</b>';
    qRow.parentNode.insertBefore(sub, qRow);
    const rSh = row('cSh', 'Sombras'), rF = row('cFps', 'Limite de FPS'), rFs = row('cFpsS', 'Mostrar FPS na tela');
    qRow.after(rSh); rSh.after(rF); rF.after(rFs);
    const tip = document.createElement('p'); tip.className = 'sm'; tip.textContent = 'Se o jogo travar: qualidade Baixa, sombras desligadas e 30 FPS. A distância de visão se ajusta sozinha.'; rFs.after(tip);
  }
  function paint() {
    if (!$('cQ')) return; $('cQ').textContent = QN[q()]; $('cSh').textContent = CFG.sh ? 'Ligadas' : 'Desligadas';
    $('cFps').textContent = CFG.fps ? '30 FPS' : '60 FPS'; $('cFpsS').textContent = CFG.showFps ? 'Ligado' : 'Desligado';
  }
  if ($('cQ')) {
    $('cQ').onclick = () => { CFG.q = (q() + 1) % 4; saveCfg(); applyQ(); paint(); };
    $('cSh').onclick = () => { CFG.sh = CFG.sh ? 0 : 1; saveCfg(); applyQ(); paint(); };
    $('cFps').onclick = () => { CFG.fps = CFG.fps ? 0 : 1; saveCfg(); paint(); };
    $('cFpsS').onclick = () => { CFG.showFps = CFG.showFps ? 0 : 1; saveCfg(); paint(); fpsEl.style.display = CFG.showFps ? 'block' : 'none'; };
    $('cfgb').addEventListener('click', () => setTimeout(paint, 0));
  }

  // ---------- limite de FPS e contador ----------
  const fpsEl = document.createElement('div'); fpsEl.id = 'dzFps'; fpsEl.style.cssText = 'position:fixed;left:calc(max(10px,env(safe-area-inset-left)) + 112px);top:calc(env(safe-area-inset-top,0px) + 14px);z-index:30;font:700 10px/1.2 system-ui;color:#c8ffd8;background:rgba(0,0,0,.4);padding:3px 7px;border-radius:5px;pointer-events:none;white-space:nowrap;display:' + (CFG.showFps ? 'block' : 'none'); document.body.appendChild(fpsEl);
  let lastF = 0, fN = 0, fT = 0;
  const _loop = window.loop;
  if (typeof _loop === 'function') window.loop = function (t) {
    if (CFG.fps && lastF && t - lastF < 30.5) { requestAnimationFrame(window.loop); return; }  // 30 FPS: pula quadros
    lastF = t; fN++; if (t - fT > 1000) { { /* distância automática: FPS baixo -> enxerga menos; FPS bom -> volta */ const fps = fN * 1000 / (t - fT), alvo = CFG.fps ? 27 : 50, k0 = window.__rdK || 1; let k = k0; if (fps < alvo * .8) k = Math.max(.5, k - .1); else if (fps > alvo * .95) k = Math.min(1, k + .05); if (q() >= 2) k = 1; /* Alta/Ultra: distância e neblina como o jogador escolheu (não embaça) */ if (k !== k0 && mode !== 'lobby') { window.__rdK = k; applyRD(); } } if (CFG.showFps) fpsEl.textContent = Math.round(fN * 1000 / (t - fT)) + ' FPS · ' + (ren.info.render.calls | 0) + ' desenhos'; fN = 0; fT = t; }
    _loop(t);
  };

  // ---------- objetos parados congelados + some de longe ----------
  const CULL = []; let frozen = 0; if (window.__dzVegCull) CULL.push(...window.__dzVegCull); // blocos de vegetação
  function freeze() {
    if (frozen) return; frozen = 1;
    const dyn = new Set(); for (const d of (typeof doors !== 'undefined' ? doors : [])) if (d.piv) dyn.add(d.piv);
    for (const c of (typeof CARS !== 'undefined' ? CARS : [])) if (c.g) dyn.add(c.g);
    const list = window.__dzWorldAdds || [];
    const fr = o => { if (dyn.has(o)) { for (const ch of o.children) fr(ch); return; } o.updateMatrix(); o.matrixAutoUpdate = false; for (const ch of o.children) fr(ch); };
    for (const o of list) { if (!o || dyn.has(o)) continue; fr(o); o.updateMatrixWorld(true); }
    // terreno e mar também não se mexem
    sc.children.forEach(o => { if (o.isMesh && o.geometry && (o.geometry === (typeof TER !== 'undefined' && TER.g))) { o.updateMatrix(); o.matrixAutoUpdate = false; } });
    // lista para sumir de longe: malhas grandes do mundo e grupos de prédio
    const s = new T.Sphere();
    for (const o of list) {
      if (!o || dyn.has(o)) continue;
      if (o.isMesh && o.geometry) { if (!o.geometry.boundingSphere) o.geometry.computeBoundingSphere(); s.copy(o.geometry.boundingSphere).applyMatrix4(o.matrixWorld); if (s.radius > 300) continue; CULL.push({ o, x: s.center.x, z: s.center.z, r: s.radius, glass: o.renderOrder === 2, int: (window.DZMATINT || []).includes(o.material) }); }
      else if (o.isGroup) { const bb = new T.Box3().setFromObject(o); if (bb.isEmpty()) continue; bb.getBoundingSphere(s); if (s.radius > 300) continue; CULL.push({ o, x: s.center.x, z: s.center.z, r: s.radius, grp: 1 });
        o.traverse(m => { if (m !== o && m.isMesh && m.renderOrder === 2 && m.geometry) { if (!m.geometry.boundingSphere) m.geometry.computeBoundingSphere(); const s2 = m.geometry.boundingSphere.clone().applyMatrix4(m.matrixWorld); CULL.push({ o: m, x: s2.center.x, z: s2.center.z, r: s2.radius, glass: 1 }); } }); }
    }
    cullNow();
  }
  function cullNow() {
    if (!frozen || mode === 'lobby') return; /* no lobby o mapa fica escondido */ const px = cam.position.x, pz = cam.position.z, high = mode === 'plane' || mode === 'sky' || mode === 'chute' || cam.position.y > 120;
    const RD = high ? (q() === 0 ? 420 : 650) : DZRD(), GD = Math.min(RD, [90, 130, 180, 240][q()]), ID = high ? 0 : Math.min(RD, [45, 65, 90, 130][q()]);
    for (const e of CULL) { const d = Math.hypot(e.x - px, e.z - pz) - e.r, v = d < (e.int ? ID : e.glass ? GD : RD); if (e.o.visible !== v) e.o.visible = v; }
  }
  setInterval(cullNow, 300);
  // congela quando o mapa terminar de montar
  // ---------- CENA ESTÁTICA: o three.js não percorre mais o que não se mexe ----------
  // Antes, a cada quadro, o renderizador recalculava a posição de ~96 mil objetos (prédios, muros, ruas, árvores...):
  // quase metade do tempo do processador. Agora cada objeto de topo que é todo parado (ele e tudo dentro dele)
  // só recalcula se alguém mexer nele (updateMatrix marca "precisa atualizar").
  const STAT = new WeakSet();
  const allStatic = o => { if (o.matrixAutoUpdate) return false; for (const c of o.children) if (!allStatic(c)) return false; return true; };
  const _umw = T.Object3D.prototype.updateMatrixWorld;
  function sweepStatic() {
    if (mode === 'lobby' && !window.__dzWorldDone) return;
    for (const o of sc.children) {
      if (STAT.has(o) || o.isCamera || o.isLight) continue;
      if (!allStatic(o)) continue;
      _umw.call(o, true); STAT.add(o); o.__n = o.children.length;
      o.updateMatrixWorld = function (force) { // só desce na árvore se algo mudou aqui dentro
        if (this.children.length !== this.__n) { delete this.updateMatrixWorld; STAT.delete(this); return _umw.call(this, true); } // ganhou filho novo: volta ao normal
        if (this.matrixWorldNeedsUpdate || this.__dzDirty) { this.__dzDirty = 0; _umw.call(this, true); }
      };
    }
  }
  // updateMatrix de um filho parado acorda o objeto de topo dele
  { const _um = T.Object3D.prototype.updateMatrix; T.Object3D.prototype.updateMatrix = function () { _um.call(this); if (this.matrixAutoUpdate) return; let r = this; while (r.parent && r.parent !== sc) r = r.parent; if (r !== this && STAT.has(r)) r.__dzDirty = 1; }; }
  // o que está escondido (bot longe, peça desligada) não recalcula posição a cada quadro;
  // quem precisar da posição dele pede na hora (getWorldPosition atualiza sozinho)
  { const _u2 = T.Object3D.prototype.updateMatrixWorld; T.Object3D.prototype.updateMatrixWorld = function (force) { if (!this.visible && !force && !this.isScene) return; return _u2.call(this, force); }; }
  setInterval(() => { try { sweepStatic(); } catch (e) { } }, 2000);
  window.dzSweepStatic = sweepStatic;
  const tryFreeze = () => { if (window.__dzWorldDone) { freeze(); return; } setTimeout(tryFreeze, 400); };
  setTimeout(tryFreeze, 500);
  window.DZPERF = { freeze, cullNow, CULL };
  try { applyQ(); paint(); } catch (e) { console.warn('perf', e); }
})();
