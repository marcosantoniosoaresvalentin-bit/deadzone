/* Deadzone · features/match-panel.js
 * PAREAMENTO NO QUADRO DO MAPA (estilo PUBG Mobile), em vez da tela cheia:
 *  - ao iniciar, o quadro do mapa no lobby continua mostrando o mapa escolhido e, ao lado, "PAREANDO 00:05"
 *    (tempo desde que tocou em iniciar) e "Tempo estimado 00:10";
 *  - vale para todos do grupo: quando o líder inicia, os amigos também veem o pareamento no quadro deles;
 *  - tocar no quadro do mapa (ou em Iniciar) durante o pareamento pergunta se quer cancelar.
 */
(function () {
  const $ = id => document.getElementById(id);
  const css = document.createElement('style'); css.textContent = `
#qo,#dzPtyLd{display:none!important}
#d43mo.mm{box-shadow:0 0 0 2px #ffc933 inset}
#d43mo.mm #d43ms,#d43mo.mm>em{display:none!important}
#d43mo .mmx{display:none;margin-top:calc(6*var(--u,1px));line-height:1.15}
#d43mo.mm .mmx{display:block}
#d43mo .mmx .l1{display:flex;align-items:center;gap:calc(10*var(--u,1px));font:italic 900 calc(30*var(--u,1px))/1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:1px;color:#ffc933}
#d43mo .mmx .l1 b{font:inherit;color:#fff;font-variant-numeric:tabular-nums}
#d43mo .mmx .sp{width:calc(22*var(--u,1px));height:calc(22*var(--u,1px));border:calc(4*var(--u,1px)) solid rgba(255,255,255,.25);border-top-color:#ffc933;border-radius:50%;animation:dzmm .8s linear infinite;flex:none}
#d43mo .mmx .l2{font:700 calc(21*var(--u,1px))/1.2 system-ui;color:#c9d1d8;margin-top:calc(4*var(--u,1px))}
#d43mo .mmx .l2 i{font-style:normal;color:#ffd65c}
@keyframes dzmm{to{transform:rotate(360deg)}}
#dzMmC{position:fixed;inset:0;z-index:2147483100;display:none;align-items:center;justify-content:center;background:rgba(4,6,9,.6);font-family:system-ui,sans-serif;color:#fff}
#dzMmC .bx{width:min(360px,84vw);background:linear-gradient(180deg,#20262d,#13171b);border:1px solid rgba(255,201,51,.45);border-radius:8px;padding:18px 20px;text-align:center}
#dzMmC h3{margin:0 0 8px;font:italic 900 20px/1.1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:.5px}
#dzMmC p{margin:0 0 14px;color:#c9cfd6;font-size:13px}
#dzMmC .ac{display:flex;gap:10px;justify-content:center}
#dzMmC button{border:0;border-radius:5px;padding:10px 16px;font:800 13px system-ui}
#dzMmC .no{background:rgba(255,255,255,.1);color:#fff}#dzMmC .go{background:linear-gradient(180deg,#ffd65c,#f0a91c);color:#2a1a00}`;
  document.head.appendChild(css);
  const C = document.createElement('div'); C.id = 'dzMmC';
  C.innerHTML = '<div class="bx"><h3>CANCELAR PAREAMENTO?</h3><p></p><div class="ac"><button type="button" class="no">Continuar</button><button type="button" class="go">Cancelar</button></div></div>';
  document.body.appendChild(C);
  const fmt = s => { s = Math.max(0, Math.floor(s)); return String(Math.floor(s / 60)).padStart(2, '0') + ':' + String(s % 60).padStart(2, '0'); };
  let t0 = 0, kind = '', est = 10;
  function box() {
    const card = $('d43mo'); if (!card) return null;
    let x = card.querySelector('.mmx');
    if (!x) { const host = $('d43mn') && $('d43mn').parentNode; if (!host) return null; x = document.createElement('div'); x.className = 'mmx'; x.innerHTML = '<div class="l1"><span class="sp"></span>PAREANDO <b>00:00</b></div><div class="l2">Tempo estimado: <i>00:10</i></div>'; host.appendChild(x); }
    return x;
  }
  function state() {
    const qo = $('qo'), ld = $('dzPtyLd');
    if (qo && qo.style.display === 'flex') return 'fila';
    if (ld && ld.style.display === 'flex') return 'grupo';
    return '';
  }
  setInterval(() => {
    try {
      const k = (typeof mode === 'undefined' || mode === 'lobby') ? state() : '';
      const card = $('d43mo'); if (!card) return;
      if (k && !kind) { t0 = Date.now(); est = k === 'grupo' ? 8 : 10; }
      if (!k && kind) { card.classList.remove('mm'); C.style.display = 'none'; }
      kind = k; if (!k) return;
      const x = box(); if (!x) return; card.classList.add('mm');
      const el = (Date.now() - t0) / 1000;
      x.querySelector('.l1 b').textContent = fmt(el);
      x.querySelector('.l2').innerHTML = k === 'grupo' ? 'Equipe · tempo estimado: <i>' + fmt(est) + '</i>' : 'Tempo estimado: <i>' + fmt(Math.max(est, Math.ceil(el))) + '</i>';
    } catch (e) { }
  }, 250);
  // tocar no quadro do mapa (ou em Iniciar) durante o pareamento: pergunta se quer cancelar
  window.addEventListener('click', e => {
    if (!kind || !e.isTrusted) return; // cliques do próprio jogo (entrar na partida) passam
    const t = e.target.closest && e.target.closest('#d43mo,#mapb,#go'); if (!t) return;
    e.preventDefault(); e.stopImmediatePropagation();
    C.querySelector('p').textContent = kind === 'grupo' ? 'O líder do grupo iniciou a partida. Se cancelar, você não entra com a equipe.' : 'Você vai sair da fila e voltar ao lobby.';
    C.style.display = 'flex';
  }, true);
  C.querySelector('.no').addEventListener('click', () => { C.style.display = 'none'; });
  C.querySelector('.go').addEventListener('click', () => {
    C.style.display = 'none';
    try { if (kind === 'fila' && $('qx')) $('qx').click(); } catch (e) { }
    try { if (kind === 'grupo') { const ld = $('dzPtyLd'); if (ld) ld.style.display = 'none'; window.dzPartyCancel && dzPartyCancel(); } } catch (e) { }
  });
})();
