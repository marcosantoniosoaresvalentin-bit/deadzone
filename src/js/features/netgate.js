/* Deadzone · features/netgate.js
 * O JOGO SÓ FUNCIONA ONLINE (como Free Fire / PUBG Mobile):
 *  - sem internet ao abrir: tela "Erro de conexão" por cima de tudo, com "Tentar novamente"; não dá para jogar;
 *  - perdeu a internet no meio do jogo: "Conexão perdida · Reconectando..." bloqueia a tela;
 *    voltou em até 30 s, continua; passou disso numa partida, ela é encerrada e você volta ao lobby.
 * A conferência é um pedido mínimo (sem nenhum dado do jogador) a cada 5 s.
 */
(function () {
  const URLS = ['https://www.gstatic.com/generate_204', 'https://www.cloudflare.com/cdn-cgi/trace'];
  const css = document.createElement('style'); css.textContent = `
#dzNet{position:fixed;inset:0;z-index:2147483647;display:none;align-items:center;justify-content:center;background:rgba(4,6,9,.86);font-family:system-ui,sans-serif;color:#fff;touch-action:none}
#dzNet .bx{width:min(400px,84vw);background:linear-gradient(180deg,#20262d,#13171b);border:1px solid rgba(255,255,255,.14);border-radius:8px;padding:20px 22px 18px;text-align:center;box-shadow:0 12px 44px rgba(0,0,0,.7)}
#dzNet svg{width:46px;height:46px;color:#ff5a4a;margin-bottom:6px}
#dzNet h3{margin:0 0 8px;font:italic 900 22px/1.1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:.5px}
#dzNet p{margin:0 0 16px;color:#c9cfd6;font-size:14px;line-height:1.4}
#dzNet button{border:0;border-radius:5px;padding:11px 26px;font:800 14px system-ui;background:linear-gradient(180deg,#ffd65c,#f0a91c);color:#2a1a00}
#dzNet .sp{display:inline-block;width:16px;height:16px;border:3px solid rgba(255,255,255,.25);border-top-color:#ffd65c;border-radius:50%;animation:dzsp .8s linear infinite;vertical-align:-3px;margin-right:8px}
@keyframes dzsp{to{transform:rotate(360deg)}}`;
  document.head.appendChild(css);
  const W = document.createElement('div'); W.id = 'dzNet';
  W.innerHTML = '<div class="bx"><svg viewBox="0 0 24 24"><path fill="currentColor" d="M12 4C7.3 4 3.1 5.9 0 9l2 2c2.6-2.6 6.1-4.1 10-4.1s7.4 1.6 10 4.1l2-2C20.9 5.9 16.7 4 12 4zm-6 9l2 2c1.1-1.1 2.5-1.7 4-1.7s2.9.6 4 1.7l2-2c-1.6-1.6-3.7-2.5-6-2.5s-4.4.9-6 2.5zm6 4a2 2 0 1 0 0 4 2 2 0 0 0 0-4z"/><path stroke="currentColor" stroke-width="2.2" d="M3 3l18 18"/></svg><h3></h3><p></p><button type="button">Tentar novamente</button></div>';
  (document.body || document.documentElement).appendChild(W);
  const h3 = W.querySelector('h3'), pp = W.querySelector('p'), btn = W.querySelector('button');
  for (const ev of ['pointerdown', 'touchstart', 'touchmove', 'mousedown', 'click', 'keydown']) W.addEventListener(ev, e => { if (e.target !== btn) { e.stopPropagation(); } }, { capture: true, passive: false });

  let online = null, fails = 0, lostAt = 0, busy = false, kicked = false;
  const inMatch = () => { try { return typeof mode !== 'undefined' && mode !== 'lobby'; } catch (e) { return false; } };
  function ping(u) {
    return new Promise(res => {
      const c = new AbortController(), t = setTimeout(() => { c.abort(); res(false); }, 6000);
      fetch(u + (u.indexOf('?') < 0 ? '?' : '&') + 't=' + Date.now(), { mode: 'no-cors', cache: 'no-store', signal: c.signal })
        .then(() => { clearTimeout(t); res(true); }, () => { clearTimeout(t); res(false); });
    });
  }
  async function probe() {
    if (navigator.onLine === false) return false;
    for (const u of URLS) if (await ping(u)) return true;
    return false;
  }
  function showLost() {
    if (document.body && W !== document.body.lastElementChild) document.body.appendChild(W); // por cima da tela de carregamento
    W.style.display = 'flex';
    if (inMatch() && lostAt) {
      const s = Math.max(0, 30 - Math.round((Date.now() - lostAt) / 1000));
      h3.textContent = 'CONEXÃO PERDIDA';
      pp.innerHTML = '<span class="sp"></span>Reconectando... ' + s + ' s';
      btn.style.display = 'none';
      if (s <= 0) kicked = true;
    } else {
      h3.textContent = 'ERRO DE CONEXÃO';
      pp.textContent = 'Não foi possível conectar ao servidor. Verifique sua conexão com a internet e tente novamente.';
      btn.style.display = 'inline-block';
    }
    try { if (typeof firing !== 'undefined') firing = 0; } catch (e) { }
  }
  async function check() {
    if (busy) return; busy = true;
    const ok = await probe(); busy = false;
    if (ok) {
      fails = 0;
      if (kicked) { location.reload(); return; }       // ficou fora tempo demais: a partida acabou, volta ao lobby
      online = true; lostAt = 0; W.style.display = 'none'; return;
    }
    fails++;
    if (online === null || fails >= 2 || navigator.onLine === false) { // ao abrir: na hora; no meio: 2 falhas seguidas
      if (online !== false) lostAt = Date.now();
      online = false; showLost();
    }
  }
  btn.addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); pp.innerHTML = '<span class="sp"></span>Conectando...'; btn.style.display = 'none'; check().then(() => { if (online === false) showLost(); }); });
  addEventListener('offline', () => { fails = 2; if (online !== false) lostAt = Date.now(); online = false; showLost(); });
  addEventListener('online', check);
  setInterval(() => { if (online === false) showLost(); }, 1000);  // atualiza o contador
  setInterval(check, 5000);
  check();
  window.dzOnline = () => online === true;
})();
