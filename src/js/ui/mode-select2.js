/* Deadzone · ui/mode-select2.js
 * TELA DE MODO E MAPA (estilo battle royale): tudo num lugar só.
 *  - Abas no topo: Battle Royale · Contra Squad · Duelo · Treinamento (cada aba mostra os mapas dela)
 *  - Lateral: Ranqueada / Normal (só no Battle Royale)
 *  - Canto direito: tamanho da equipe (Solo/Duo/Trio/Squad, 3x3/4x4, 1x1/2x2), autocompletar equipe, Salas e fechar
 *  - Cartões com a foto do mapa, nome, tamanho e descrição; mapa não baixado fica apagado com barra de download
 *  - CONFIRMAR guarda a escolha (o INICIAR do lobby começa a partida)
 * Substitui o painel antigo (#mpn), que continua no código só como base do pareamento.
 */
(function () {
  const $ = id => document.getElementById(id);
  const LS = { get: (k, d) => { try { const v = localStorage.getItem(k); return v == null ? d : v; } catch (e) { return d; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch (e) { } } };

  // ---------- modos e mapas ----------
  const TABS = [
    { id: 'br', n: 'Battle Royale', mode: 'classic', team: [['solo', 'Solo'], ['duo', 'Duo'], ['trio', 'Trio'], ['squad', 'Squad']], rank: 1,
      maps: [
        { id: 'Zona Morta', n: 'Ilha Zona Morta', sz: '8 km × 8 km', d: '100 jogadores · cidades, ruínas, montanhas e lagoas', img: 'assets/images/load2.jpg', big: 1, tag: 'NOVO' },
        { id: 'Aleatório', n: 'Mapa aleatório', sz: 'Sorteio', d: 'Cai num mapa do Battle Royale escolhido na hora', img: 'assets/images/load3.jpg' }
      ] },
    { id: 'sq', n: 'Contra Squad', mode: 'squad', team: [['3v3', '3 x 3'], ['4v4', '4 x 4']],
      maps: [{ id: 'Armazéns do Porto', n: 'Armazéns do Porto', sz: '120 m × 120 m', d: 'Equipe contra equipe · renascimento rápido', img: 'assets/images/tdm.jpg', big: 1 }] },
    { id: 'du', n: 'Duelo', mode: 'pvp', team: [['1v1', '1 x 1'], ['2v2', '2 x 2']],
      maps: [{ id: 'Pátio de Containers', n: 'Pátio de Containers', sz: '30 m × 70 m', d: 'Mano a mano entre os contêineres', img: 'assets/images/duel.jpg', big: 1 }] },
    { id: 'tr', n: 'Treinamento', mode: 'train', team: null,
      // no Rush o treinamento é a Vila de Treino (cidade murada com bots); no Realista, o Campo de Treino
      get maps() { return LS.get('dzStyle', 'real') === 'rush'
        ? [{ id: 'Vila de Treino', n: 'Vila de Treino', sz: '100 m × 100 m', d: 'Cidade murada: escolha a arma no arsenal e treine a capa nos bots', img: 'assets/images/train2.jpg', big: 1 }]
        : [{ id: 'Campo de Treino', n: 'Campo de Treino', sz: '80 m × 240 m', d: 'Teste armas, alvos a várias distâncias e veículos', img: 'assets/images/train.jpg', big: 1 }]; } }
  ];
  // estado de download de cada mapa (todos os mapas atuais já vêm no jogo; mapas futuros podem ser baixados à parte)
  const DL = {}; // id -> { done: bool, p: 0..1 }
  const isDl = m => !m.pack || (DL[m.id] && DL[m.id].done) || LS.get('dzMapDl_' + m.id) === '1';

  // ---------- estado salvo ----------
  const modeToTab = { classic: 'br', squad: 'sq', pvp: 'du', train: 'tr' };
  let tab = modeToTab[LS.get('dzSelectedMode', LS.get('dzMode', 'classic'))] || 'br';
  const sel = { br: LS.get('dzMsMap_br', 'Zona Morta'), sq: 'Armazéns do Porto', du: 'Pátio de Containers', tr: 'Campo de Treino' };
  Object.defineProperty(sel, 'tr', { get() { return TABS.find(t => t.id === 'tr').maps[0].id; }, set() { } }); // mapa do treino segue o estilo (Realista/Rush)
  const team = { br: LS.get('deadzone_party_mode', 'squad'), sq: LS.get('dzMsSize_sq', '4v4'), du: LS.get('dzMsSize_du', '1v1'), tr: null };
  if (!['solo', 'duo', 'trio', 'squad'].includes(team.br)) team.br = 'squad';
  let ranked = LS.get('dzRanked', '1') !== '0';
  let auto = LS.get('dzAutoPair', '1') !== '0';

  // ---------- visual ----------
  const css = document.createElement('style'); css.textContent = `
#dzMS{position:fixed;inset:0;z-index:65;display:none;color:#e9edf0;font-family:Bahnschrift,"Roboto Condensed","Arial Narrow",system-ui,sans-serif;
 background:radial-gradient(120% 90% at 70% 0%,rgba(40,52,60,.55),rgba(6,8,10,.96) 70%),url(assets/images/load1.jpg) center/cover;user-select:none;-webkit-user-select:none}
#dzMS:before{content:'';position:absolute;inset:0;background:linear-gradient(90deg,rgba(5,7,9,.92) 0,rgba(5,7,9,.55) 18%,rgba(5,7,9,.6) 100%);pointer-events:none}
#dzMS .w{position:absolute;inset:0;display:grid;grid-template-columns:clamp(86px,13vw,150px) minmax(0,1fr);grid-template-rows:auto 1fr auto;padding:max(8px,env(safe-area-inset-top)) max(10px,env(safe-area-inset-right)) max(8px,env(safe-area-inset-bottom)) max(10px,env(safe-area-inset-left));gap:1.2vh 12px}
#dzMS .top{grid-column:1/3;display:flex;align-items:center;gap:10px;min-width:0}
#dzMS .bk{width:clamp(34px,7vh,44px);height:clamp(34px,7vh,44px);border-radius:7px;border:1px solid rgba(255,255,255,.18);background:rgba(255,255,255,.06);color:#fff;font:900 22px system-ui;flex:none}
#dzMS .tt{font:italic 900 clamp(16px,4.6vh,24px)/1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:1px;white-space:nowrap}
#dzMS .tt span{color:#ffc933}
#dzMS .tabs{display:flex;gap:2px;margin-left:clamp(6px,2vw,24px);background:rgba(0,0,0,.35);border:1px solid rgba(255,255,255,.1);border-radius:6px;padding:3px;overflow-x:auto;scrollbar-width:none;min-width:0}
#dzMS .tabs::-webkit-scrollbar{display:none}
#dzMS .tabs button{border:0;background:transparent;color:#aeb6bd;font:800 clamp(11px,3.3vh,14px)/1 inherit;padding:clamp(7px,1.9vh,10px) clamp(10px,2vw,18px);border-radius:4px;white-space:nowrap;letter-spacing:.3px}
#dzMS .tabs button.on{background:linear-gradient(180deg,#ffd65c,#f0a91c);color:#2a1a00;box-shadow:0 2px 10px rgba(240,169,28,.35)}
#dzMS .rt{margin-left:auto;display:flex;align-items:center;gap:8px;flex:none}
#dzMS .chip{display:flex;align-items:center;gap:6px;background:rgba(0,0,0,.45);border:1px solid rgba(255,255,255,.16);border-radius:6px;padding:0 10px;height:clamp(30px,6.4vh,38px);font:700 clamp(11px,3vh,13px) inherit;color:#e4e9ed;white-space:nowrap}
#dzMS .chip.tg{cursor:pointer}#dzMS .chip.tg i{width:30px;height:16px;border-radius:9px;background:rgba(255,255,255,.2);position:relative;display:inline-block}
#dzMS .chip.tg i:after{content:'';position:absolute;left:2px;top:2px;width:12px;height:12px;border-radius:50%;background:#cfd6dc;transition:left .15s}
#dzMS .chip.tg.on i{background:#f0a91c}#dzMS .chip.tg.on i:after{left:16px;background:#fff}
#dzMS .team{display:flex;gap:2px;padding:2px}#dzMS .team button{border:0;background:transparent;color:#aeb6bd;font:800 clamp(10px,2.9vh,12px) inherit;padding:0 9px;height:100%;border-radius:4px}
#dzMS .team button.on{background:rgba(255,201,51,.18);color:#ffd65c;box-shadow:inset 0 0 0 1px rgba(255,201,51,.6)}
#dzMS .x{width:clamp(34px,7vh,44px);height:clamp(34px,7vh,44px);border-radius:7px;border:1px solid rgba(255,255,255,.18);background:rgba(255,255,255,.06);color:#fff;font:900 18px system-ui;flex:none}
#dzMS .side{display:flex;flex-direction:column;justify-content:center;gap:1.6vh;padding-right:6px;border-right:1px solid rgba(255,255,255,.08)}
#dzMS .side button{border:0;background:transparent;color:#7f888f;font:italic 900 clamp(14px,4.2vh,22px)/1.1 Impact,Haettenschweiler,"Arial Black",sans-serif;text-align:left;padding:.8vh 4px;letter-spacing:.5px;position:relative}
#dzMS .side button.on{color:#fff}#dzMS .side button.on:after{content:'';position:absolute;left:4px;bottom:-.4vh;width:46%;height:3px;border-radius:2px;background:#ffc933}
#dzMS .side button:disabled{opacity:.28}
#dzMS .side small{color:#8d969d;font-size:clamp(9px,2.4vh,11px);line-height:1.3;padding:0 4px}
#dzMS .grid{display:grid;grid-template-columns:repeat(3,1fr);grid-auto-rows:1fr;gap:clamp(6px,1.3vw,12px);min-height:0;overflow:hidden}
#dzMS .card{position:relative;border-radius:6px;overflow:hidden;background:#11171c center/cover no-repeat;border:2px solid rgba(255,255,255,.08);cursor:pointer;min-height:0;transition:transform .12s,border-color .12s}
#dzMS .card.big{grid-row:span 2}
#dzMS .card:before{content:'';position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 35%,rgba(0,0,0,.82) 100%)}
#dzMS .card.on{border-color:#ffc933;box-shadow:0 0 0 1px #ffc933,0 0 18px rgba(255,201,51,.35)}
#dzMS .card.on:after{content:'✓';position:absolute;right:8px;top:8px;width:24px;height:24px;border-radius:50%;background:#ffc933;color:#231700;font:900 15px/24px system-ui;text-align:center}
#dzMS .card .tag{position:absolute;left:0;top:8px;background:#ffc933;color:#231700;font:900 11px system-ui;padding:3px 8px 3px 6px;clip-path:polygon(0 0,100% 0,88% 100%,0 100%)}
#dzMS .card .nm{position:absolute;left:10px;right:10px;bottom:clamp(6px,1.6vh,12px);z-index:1}
#dzMS .card .nm b{display:block;font:italic 900 clamp(14px,4.2vh,24px)/1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:.5px;text-shadow:0 2px 6px #000}
#dzMS .card .nm b em{font:700 clamp(10px,2.6vh,12px) system-ui;font-style:normal;color:#ffd65c;margin-left:8px;letter-spacing:0}
#dzMS .card .nm small{display:block;margin-top:4px;color:#d3d9de;font-size:clamp(9px,2.5vh,12px);text-shadow:0 1px 3px #000}
#dzMS .card.lock{cursor:default;filter:grayscale(.9) brightness(.55)}
#dzMS .card.lock .nm b em{color:#cfd6dc}
#dzMS .card.nodl{filter:saturate(.35) brightness(.6)}
#dzMS .card .dl{position:absolute;left:10px;right:10px;top:50%;transform:translateY(-50%);z-index:1;text-align:center;display:none}
#dzMS .card.nodl .dl{display:block}
#dzMS .card .dl button{border:0;border-radius:5px;background:rgba(0,0,0,.6);color:#fff;border:1px solid rgba(255,255,255,.35);font:800 13px system-ui;padding:8px 16px}
#dzMS .card .dl i{display:block;height:6px;border-radius:3px;background:rgba(255,255,255,.2);overflow:hidden;margin-top:8px}#dzMS .card .dl i u{display:block;height:100%;width:0;background:#ffc933}
#dzMS .bot{grid-column:2;display:flex;align-items:center;gap:8px;min-width:0}#dzMS .bot>*{flex:none}#dzMS .bot .info{flex:1 1 auto}
#dzMS .bot .info{flex:1;min-width:0;text-align:right;color:#aeb6bd;font-size:clamp(10px,2.8vh,13px);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#dzMS .bot .info b{color:#fff}
#dzMS .ok{border:0;border-radius:6px;background:linear-gradient(180deg,#ffd65c,#f0a91c);color:#2a1a00;font:italic 900 clamp(15px,4.4vh,22px)/1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:1px;padding:clamp(9px,2.4vh,14px) clamp(26px,5vw,52px);box-shadow:0 4px 18px rgba(240,169,28,.35)}
#dzMS .room{border:1px solid rgba(255,255,255,.2);border-radius:6px;background:rgba(255,255,255,.06);color:#fff;font:800 clamp(11px,3vh,13px) system-ui;padding:clamp(9px,2.4vh,12px) 14px}
#dzMS .room:disabled{opacity:.3}
#dzMS .sty{display:flex;gap:2px;margin-left:clamp(6px,1.6vw,18px);background:rgba(0,0,0,.4);border:1px solid rgba(255,255,255,.14);border-radius:6px;padding:3px;flex:none}
#dzMS .sty button{border:0;background:transparent;color:#aeb6bd;font:italic 900 clamp(11px,3.2vh,14px)/1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:.6px;padding:clamp(6px,1.7vh,9px) clamp(9px,1.6vw,14px);border-radius:4px}
#dzMS .sty button.on[data-sty="real"]{background:#3a8dde;color:#fff}#dzMS .sty button.on[data-sty="rush"]{background:linear-gradient(180deg,#ff6a3d,#e0331b);color:#fff;box-shadow:0 2px 10px rgba(224,51,27,.4)}
#dzMS.rush .tt span{color:#ff5a36}#dzMS.rush:before{background:linear-gradient(90deg,rgba(26,6,4,.93) 0,rgba(20,7,5,.6) 18%,rgba(12,5,4,.62) 100%)}
#dzMS.rush .ok{background:linear-gradient(180deg,#ff7a4a,#e0331b);color:#fff}
#dzMS.rush .tabs button.on{background:linear-gradient(180deg,#ff7a4a,#e0331b);color:#fff;box-shadow:0 2px 10px rgba(224,51,27,.35)}
@media (max-height:380px){#dzMS .card .nm small{display:none}}@media (max-width:1000px){#dzMS .bot .info{visibility:hidden}}#dzMS .top{overflow:hidden}#dzMS .grid,#dzMS .card{min-width:0}`;
  document.head.appendChild(css);

  const R = document.createElement('div'); R.id = 'dzMS';
  R.innerHTML = '<div class="w">' +
    '<div class="top"><button class="bk" data-a="close">‹</button><div class="tt">MODO DE <span>JOGO</span></div><div class="sty"><button data-sty="real">Realista</button><button data-sty="rush">Rush</button></div><div class="tabs"></div>' +
    '<div class="rt"><button class="x" data-a="close">✕</button></div></div>' +
    '<div class="side"><button data-r="1">Ranqueada</button><button data-r="0">Normal</button><small class="sn"></small></div>' +
    '<div class="grid"></div>' +
    '<div class="bot"><div class="chip team-wrap"><div class="team"></div></div><div class="chip tg" data-a="auto"><i></i>Completar equipe</div><div class="info"></div><button class="room" data-a="room">Salas</button><button class="ok" data-a="ok">CONFIRMAR</button></div>' +
    '</div>';
  document.body.appendChild(R);
  const q = s => R.querySelector(s);
  const T_ = () => TABS.find(t => t.id === tab);

  let style = LS.get('dzStyle', 'real');
  function paint() {
    const t = T_();
    R.classList.toggle('rush', style === 'rush'); R.querySelectorAll('.sty [data-sty]').forEach(b => b.classList.toggle('on', b.dataset.sty === style));
    q('.tt').innerHTML = style === 'rush' ? 'MODO <span>RUSH</span>' : 'MODO DE <span>JOGO</span>';
    q('.tabs').innerHTML = TABS.map(x => '<button data-t="' + x.id + '" class="' + (x.id === tab ? 'on' : '') + '">' + x.n + '</button>').join('');
    // equipe
    const tw = q('.team-wrap'); tw.style.display = t.team ? 'flex' : 'none';
    if (t.team) q('.team').innerHTML = t.team.map(([v, l]) => '<button data-tm="' + v + '" class="' + (team[tab] === v ? 'on' : '') + '">' + l + '</button>').join('');
    q('[data-a="auto"]').classList.toggle('on', auto); q('[data-a="auto"]').style.display = tab === 'tr' ? 'none' : 'flex';
    // ranqueada (só Battle Royale)
    R.querySelectorAll('.side [data-r]').forEach(b => { b.disabled = !t.rank; b.classList.toggle('on', t.rank ? (b.dataset.r === '1') === ranked : b.dataset.r === '0'); });
    q('.side').style.visibility = t.rank ? 'visible' : 'hidden'; /* Ranqueada/Normal só existe no Battle Royale */
    q('.sn').textContent = ranked ? 'Ranqueada: vale pontos de patente.' : 'Normal: não mexe na patente.';
    // mapas
    q('.grid').innerHTML = t.maps.map(m => {
      const dl = isDl(m), D = DL[m.id];
      return '<div class="card' + (m.big ? ' big' : '') + (m.lock ? ' lock' : '') + (!dl && !m.lock ? ' nodl' : '') + (sel[tab] === m.id && !m.lock ? ' on' : '') + '" data-map="' + m.id + '" style="background-image:url(' + m.img + ')">' +
        (m.tag ? '<span class="tag">' + m.tag + '</span>' : '') +
        (!dl && !m.lock ? '<div class="dl">' + (D && !D.done ? '<i><u style="width:' + Math.round(D.p * 100) + '%"></u></i>' : '<button data-dl="' + m.id + '">Baixar mapa</button>') + '</div>' : '') +
        '<div class="nm"><b>' + m.n + '<em>' + m.sz + '</em></b><small>' + m.d + '</small></div></div>';
    }).join('');
    q('.grid').style.gridTemplateColumns = t.maps.length === 1 ? 'minmax(0,1fr)' : t.maps.length === 3 ? 'minmax(0,1.5fr) minmax(0,1fr)' : 'repeat(3,minmax(0,1fr))';
    // salas: só nos modos de equipe contra equipe
    q('[data-a="room"]').disabled = !(tab === 'sq' || tab === 'du');
    // resumo
    const m = t.maps.find(x => x.id === sel[tab]) || t.maps[0], tm = t.team ? (t.team.find(x => x[0] === team[tab]) || t.team[0])[1] : '';
    q('.info').innerHTML = (style === 'rush' ? '<b style="color:#ff7a4a">RUSH</b> · ' : '') + '<b>' + t.n + '</b> · ' + m.n + (tm ? ' · ' + tm : '') + (t.rank ? ' · ' + (ranked ? 'Ranqueada' : 'Normal') : '');
  }

  function open() { paint(); R.style.display = 'block'; }
  function close() { R.style.display = 'none'; }
  window.dzOpenModes = open;

  // ---------- grava a escolha (mesmas chaves que o INICIAR do lobby lê) ----------
  function save(t) {
    const mode = t.mode, m = sel[tab];
    LS.set('dzMode', mode === 'train' ? 'classic' : mode); LS.set('dzSelectedMode', mode); LS.set('dzMsTab', tab);
    LS.set('dzAutoPair', auto ? '1' : '0'); LS.set('dzRanked', ranked ? '1' : '0'); LS.set('dzStyle', style);
    if (tab === 'br') { LS.set('deadzone_party_mode', team.br); LS.set('dzTeamSize', { solo: '1', duo: '2', trio: '3', squad: '4' }[team.br]); LS.set('dzMatchSize', '4v4'); LS.set('dzRoomType', 'normal'); LS.set('dzMapChoice', m); LS.set('dzMsMap_br', m); }
    if (tab === 'sq') { LS.set('dzMatchSize', team.sq); LS.set('dzMsSize_sq', team.sq); LS.set('dzRoomType', 'counter'); LS.set('deadzone_party_mode', team.sq === '3v3' ? 'trio' : 'squad'); }
    if (tab === 'du') { LS.set('dzMatchSize', team.du); LS.set('dzMsSize_du', team.du); LS.set('dzRoomType', 'gladiator'); LS.set('deadzone_party_mode', team.du === '2v2' ? 'duo' : 'solo'); }
    try { GMODE = mode === "train" ? "classic" : mode; } catch (e) { }
    try { const a = $('dz33-autopair'); if (a) a.checked = auto; const b = $('dz31-autopair'); if (b) b.checked = auto; } catch (e) { }
    fix();
  }
  // nome no lobby (cartão de modo e botão antigo)
  function label() {
    const t = TABS.find(x => x.id === (LS.get('dzMsTab', tab))) || T_(), m = (t.maps.find(x => x.id === (t.id === 'br' ? LS.get('dzMsMap_br', 'Zona Morta') : t.maps[0].id)) || t.maps[0]);
    const tm = t.team ? ((t.team.find(x => x[0] === (t.id === 'br' ? LS.get('deadzone_party_mode', 'squad') : LS.get('dzMsSize_' + t.id, t.team[0][0]))) || t.team[0])[1]) : '';
    return { img: m.img, map: m.n, mode: (LS.get('dzStyle', 'real') === 'rush' ? 'RUSH · ' : '') + t.n + (tm ? ' · ' + tm : '') + (t.rank ? ' · ' + (LS.get('dzRanked', '1') !== '0' ? 'Ranqueada' : 'Normal') : '') };
  }
  // o lobby antigo reescreve esses textos a cada 0,4 s: um observador devolve o nome certo na hora (sem piscar)
  const fix = () => { try { const L = label(), im = document.querySelector('#d43mo .im'); if (im && L.img && im.dataset.img !== L.img) { im.dataset.img = L.img; im.style.backgroundImage = 'url(' + L.img + ')'; im.style.backgroundSize = 'cover'; im.style.backgroundPosition = 'center'; } const a = $('d43mn'), b = $('d43ms'), c = $('mapb'); if (a && a.textContent !== L.map) a.textContent = L.map; if (b) { const s = '👥 ' + L.mode; if (b.textContent !== s) b.textContent = s; } if (c) { const s = '🗺 ' + L.mode + ' · ' + L.map; if (c.textContent !== s) c.textContent = s; } } catch (e) { } };
  try { const mo = new MutationObserver(fix); for (const id of ['d43mn', 'd43ms', 'mapb']) { const el = $(id); if (el) mo.observe(el, { childList: true, characterData: true, subtree: true }); } } catch (e) { }
  setInterval(fix, 1000); fix();

  // ---------- toques ----------
  R.addEventListener('click', e => {
    const sb = e.target.closest('[data-sty]'); if (sb) { style = sb.dataset.sty; paint(); return; }
    const tb = e.target.closest('[data-t]'); if (tb) { tab = tb.dataset.t; paint(); return; }
    const tm = e.target.closest('[data-tm]'); if (tm) { team[tab] = tm.dataset.tm; paint(); return; }
    const rk = e.target.closest('.side [data-r]'); if (rk && !rk.disabled) { ranked = rk.dataset.r === '1'; paint(); return; }
    const db = e.target.closest('[data-dl]'); if (db) { e.stopPropagation(); download(db.dataset.dl); return; }
    const cd = e.target.closest('.card'); if (cd && !cd.classList.contains('lock')) { const m = T_().maps.find(x => x.id === cd.dataset.map); if (m && isDl(m)) { sel[tab] = m.id; paint(); } return; }
    const a = e.target.closest('[data-a]'); if (!a) return;
    if (a.dataset.a === 'close') close();
    if (a.dataset.a === 'auto') { auto = !auto; paint(); }
    if (a.dataset.a === 'ok') { save(T_()); close(); try { const s = $('msg'); if (s) s.textContent = ''; } catch (er) { } }
    if (a.dataset.a === 'room' && !a.disabled) { save(T_()); LS.set('dzSelectedMode', 'room'); LS.set('dzMode', 'room'); close(); const g = $('go'); if (g) g.click(); LS.set('dzSelectedMode', T_().mode); LS.set('dzMode', T_().mode); }
  });
  // download de mapa (para mapas que venham em pacote separado no futuro)
  function download(id) {
    const m = TABS.flatMap(t => t.maps).find(x => x.id === id); if (!m || !m.pack) return;
    DL[id] = { done: false, p: 0 }; paint();
    fetch(m.pack).then(r => { const tot = +r.headers.get('content-length') || 0, rd = r.body && r.body.getReader ? r.body.getReader() : null; if (!rd) return r.blob(); let got = 0;
      const pump = () => rd.read().then(({ done, value }) => { if (done) return; got += value.length; DL[id].p = tot ? got / tot : Math.min(.95, DL[id].p + .02); paint(); return pump(); }); return pump(); })
      .then(() => { DL[id] = { done: true, p: 1 }; LS.set('dzMapDl_' + id, '1'); paint(); }).catch(() => { delete DL[id]; paint(); });
  }

  // ---------- abre esta tela no lugar do painel antigo ----------
  document.addEventListener('click', e => {
    const b = e.target.closest && e.target.closest('#mapb,#d43mo'); if (!b) return;
    e.preventDefault(); e.stopImmediatePropagation(); open();
  }, true);
  // botão antigo do lobby (d43mo) chama mapb.click() direto: também cai aqui
  try { const mb = $('mapb'); if (mb) { const o = mb.click.bind(mb); mb.click = () => open(); } } catch (e) { }

  // ---------- INICIAR do lobby: treinamento começa direto ----------
  const hookGo = () => {
    const g = $('go'); if (!g || g.__dzMS) return; const prev = g.onclick; if (!prev) return; g.__dzMS = 1;
    g.onclick = function (e) { if (LS.get('dzSelectedMode', '') === 'train') { if (e) { e.preventDefault(); e.stopImmediatePropagation && e.stopImmediatePropagation(); } try { window.dzTraining && dzTraining(); } catch (er) { } return; } return prev.call(this, e); };
  };
  hookGo(); setTimeout(hookGo, 1500); setTimeout(hookGo, 4000);
  try { if (typeof MODES !== 'undefined' && !MODES.some(m => m[0] === 'train')) MODES.push(['train', 'Treinamento']); } catch (e) { }
})();
