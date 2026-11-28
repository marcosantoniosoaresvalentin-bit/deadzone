/* Deadzone · features/updater.js
 * ATUALIZAÇÃO OBRIGATÓRIA NA TELA DE CARREGAMENTO (só no app Android), como no PUBG Mobile:
 *  - ao abrir o jogo, confere se há versão nova ANTES de deixar entrar;
 *  - se houver, baixa e instala sozinha (sem perguntar nada) com barra de progresso;
 *  - ao terminar, o jogo reabre sozinho já atualizado (não precisa fechar e abrir o app);
 *  - sem a versão nova, não entra no jogo. Sem internet, tenta de novo sozinho.
 * Não precisa instalar outro APK.
 * IMPORTANTE: a conferência acontece ANTES do jogo carregar (o carregamento do jogo é pesado e travava a tela,
 * escondendo a barra). O carregamento do jogo é parado (window.stop) até saber se há atualização:
 *  - sem atualização: marca "conferido" nesta sessão e recarrega a página (agora o jogo carrega normal);
 *  - com atualização: baixa mostrando "Baixando atualização X MB / Y MB" e a porcentagem, instala e reabre.
 */
(function () {
  if (!window.DZApp) return;
  const css = document.createElement('style'); css.textContent = `
#dzUp{position:fixed;inset:0;z-index:2147483647;display:flex;background:#05070a center/cover no-repeat url(assets/images/load2.jpg);font-family:system-ui,sans-serif;color:#fff;overflow:hidden}
#dzUp:before{content:'';position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.35) 0,rgba(0,0,0,0) 30%,rgba(0,0,0,0) 55%,rgba(0,0,0,.88) 100%)}
#dzUp .lg{position:absolute;left:4%;top:7%}#dzUp .lg b{display:block;font:900 clamp(30px,6vw,58px)/1 system-ui;letter-spacing:.14em;text-shadow:0 4px 18px rgba(0,0,0,.6)}#dzUp .lg b i{font-style:normal;color:#f3c35a}
#dzUp .ft{position:absolute;left:4%;right:4%;bottom:5%}
#dzUp .tp{color:#e9eef2;font:600 13px system-ui;margin-bottom:10px;text-shadow:0 1px 3px #000}
#dzUp .br{height:4px;background:rgba(255,255,255,.18);border-radius:2px;overflow:hidden}#dzUp .br i{display:block;height:100%;width:0;background:linear-gradient(90deg,#e0a52c,#f6cf6a);transition:width .3s}
#dzUp .pc{position:absolute;right:0;bottom:12px;font:800 14px system-ui;text-shadow:0 1px 3px #000}
html.dzupd #dzBoot{visibility:hidden!important}
#dzUp button{display:none;margin-top:10px;border:0;border-radius:5px;padding:9px 18px;font:800 14px system-ui;background:linear-gradient(180deg,#ffd65c,#f0a91c);color:#2a1a00}`;
  document.head.appendChild(css);
  const W = document.createElement('div'); W.id = 'dzUp';
  W.innerHTML = '<div class="lg"><b>DEAD<i>ZONE</i></b></div><div class="ft"><div class="tp">Verificando atualização...</div><div class="br"><i></i></div><div class="pc"></div><button type="button">Tentar de novo</button></div>';
  (document.body || document.documentElement).appendChild(W); document.documentElement.classList.add('dzupd');
  const q = s => W.querySelector(s), tp = q('.tp'), bar = q('.br i'), pc = q('.pc'), btn = q('button');
  let info = {}; try { info = JSON.parse(DZApp.info()); } catch (e) { }
  window.DZVER = info;
  const mb = n => n > 0 ? ' (' + (n / 1048576).toFixed(1).replace('.', ',') + ' MB)' : '';
  let state = 'check', av = null, tmo = 0, retry = 0;
  const show = () => { W.style.display = 'flex'; document.documentElement.classList.add('dzupd'); };
  const hide = () => { W.style.display = 'none'; document.documentElement.classList.remove('dzupd'); };
  const set = (t, p) => { tp.textContent = t; if (p != null) { bar.style.width = p + '%'; pc.textContent = p + '%'; } else pc.textContent = ''; };
  function check() {
    state = 'check'; btn.style.display = 'none'; clearTimeout(tmo);
    tmo = setTimeout(() => { if (state === 'check') offline(); }, 20000);
    try { DZApp.check(); } catch (e) { offline(); }
  }
  function offline() {
    state = 'off'; show(); set('Sem conexão. É preciso internet para conferir a atualização do jogo.'); btn.style.display = 'inline-block';
    clearTimeout(retry); retry = setTimeout(check, 5000);
  }
  function download() { state = 'down'; show(); set('Baixando atualização 0,0 MB / ' + ((av && av.size || 0) / 1048576).toFixed(1).replace('.', ',') + ' MB', 0); try { DZApp.download(); } catch (e) { offline(); } }
  btn.addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); clearTimeout(retry); if (av) download(); else { set('Verificando atualização...'); check(); } });
  window.dzUpd = function (m) {
    if (!m) return;
    if (m.st === 'none') { if (state === 'check') { state = 'ok'; clearTimeout(tmo); hide(); } }
    else if (m.st === 'offline') { if (state === 'check') { clearTimeout(tmo); if (W.style.display === 'none') state = 'ok'; else offline(); } else if (state === 'ok') { /* conferência do lobby sem internet: ignora */ } }
    else if (m.st === 'avail') { clearTimeout(tmo); av = m; if (state === 'check' || state === 'ok') download(); }
    else if (m.st === 'prog') { const tot = av && av.size || 0, f = n => (n / 1048576).toFixed(1).replace('.', ','); set(tot ? 'Baixando atualização ' + f(tot * m.p / 100) + ' MB / ' + f(tot) + ' MB' : 'Baixando atualização...', m.p); }
    else if (m.st === 'unzip') { set('Instalando atualização...', 100); }
    else if (m.st === 'ready') { state = 'restart'; set('Atualização instalada. Abrindo o jogo...', 100); setTimeout(() => { try { DZApp.restart(); } catch (e) { location.reload(); } }, 400); }
    else if (m.st === 'err') { state = 'off'; set('Não foi possível atualizar (' + (m.m || 'sem conexão') + '). Tentando de novo...'); btn.style.display = 'inline-block'; clearTimeout(retry); retry = setTimeout(download, 5000); }
  };
  // já conferiu há pouco (nesta abertura do app): deixa o jogo carregar
  let okAt = 0, ssOk = false; try { sessionStorage.setItem('dzUpT', '1'); ssOk = sessionStorage.getItem('dzUpT') === '1'; okAt = +sessionStorage.getItem('dzUpOk') || 0; } catch (e) { }
  const mark = () => { try { sessionStorage.setItem('dzUpOk', String(Date.now())); } catch (e) { } };
  const gate = ssOk && !(Date.now() - okAt < 10 * 60 * 1000);
  if (gate) {
    try { window.stop(); } catch (e) { }                // segura o carregamento do jogo enquanto confere/baixa
    const _u = window.dzUpd;
    window.dzUpd = function (m) {
      if (m && m.st === 'none' && state === 'check') { clearTimeout(tmo); state = 'reload'; mark(); set('Entrando no jogo...'); setTimeout(() => location.reload(), 150); return; }
      if (m && m.st === 'ready') mark();
      return _u(m);
    };
    check();
  } else { state = 'ok'; hide(); }
  // jogo aberto há muito tempo: confere no lobby a cada 20 min; se tiver versão nova, atualiza na hora (obrigatório)
  setInterval(() => { try { if (state === 'ok' && (typeof mode === 'undefined' || mode === 'lobby')) DZApp.check(); } catch (e) { } }, 20 * 60 * 1000);
})();
