// DEADZONE: serviço do código de 6 números por e-mail (Google Apps Script, app da Web).
//
// O jogo manda um POST com JSON {acao, token, codigo}. O token é o da conta do jogador no Firebase do jogo: o serviço
// pergunta ao Firebase de quem ele é (accounts:lookup) e usa o e-mail da conta Google dessa pessoa. Ninguém escolhe
// para onde o código vai.
//   acao "enviar":   sorteia o código, manda para o e-mail da conta e responde {ok: true, email: "an•••@gmail.com"}
//   acao "conferir": {ok: true} se o código bate (e ele deixa de valer); senão {ok: false, erro: ...}
// Erros (o jogo mostra a mensagem certa para cada um): "conta" (token ruim ou vencido), "espere" (+ s: segundos),
// "limite" (muitos códigos na hora), "cota" (o Google não deixa mandar mais e-mails hoje), "codigo" (+ resta),
// "vencido", "tentativas", "envio", "ocupado", "pedido".
// Só o resumo do código fica guardado, por 10 minutos, no cache deste script. Nada mais é guardado.
//
// A equipe (app DZ Painel) também usa este serviço, com o token da conta da equipe:
//   acao "traduzir":    {textos: [...], para: "es", de: "pt" ou ""} -> {ok: true, textos: [...]} (mesma ordem)
//   acao "admin_email": {para, assunto, texto} -> manda o e-mail a partir desta conta Google -> {ok: true, resta}
// Quem confere se o token é da equipe é o próprio Firestore do jogo: as regras só deixam a conta da equipe, no celular
// ligado ao painel, ler painel/ok. Qualquer outra conta recebe o erro "conta".
// O visual do e-mail vem do site do jogo (servidor/email.html): para mudar o visual não precisa mexer aqui.
//
// Como publicar: veja https://marcosantoniosoaresvalentin-bit.github.io/deadzone/codigo.html

// chave pública do Firebase do jogo (a mesma do site e do jogo; em duas partes só para o alarme do GitHub não disparar)
var CHAVE = "AIzaSyBBeQPtkKb2K1aH" + "-Ck_7FVYYBSnV-sFU6M";
var VALE = 600;        // segundos que o código vale
var ESPERA = 45;       // segundos entre um código e outro da mesma conta
var POR_HORA = 6;      // códigos por hora para a mesma conta
var TENTATIVAS = 5;    // tentativas erradas por código
// visual do e-mail no site do jogo: fica 15 minutos no cache; se o site não responder, vai o visual simples daqui
var MODELO_URL = "https://marcosantoniosoaresvalentin-bit.github.io/deadzone/servidor/email.html";
var MODELO_CACHE = 900;

function doPost(e) {
  var q = {};
  try {
    q = JSON.parse((e && e.postData && e.postData.contents) || "{}");
  } catch (x) {
    return responder({ ok: false, erro: "pedido" });
  }
  var acao = String(q.acao || "");
  if (acao === "traduzir" || acao === "admin_email") {
    if (!equipe(String(q.token || ""))) return responder({ ok: false, erro: "conta" });
    return responder(acao === "traduzir" ? traduzir(q) : emailEquipe(q));
  }
  if (acao !== "enviar" && acao !== "conferir") return responder({ ok: false, erro: "pedido" });
  var conta = quem(String(q.token || ""));
  if (!conta) return responder({ ok: false, erro: "conta" });
  if (acao === "conferir") return responder(travado(function () { return conferir(conta, String(q.codigo || "")); }));
  var r = travado(function () { return reservar(conta); });
  if (!r.ok) return responder(r);
  try {
    mandar(conta.email, r.codigo);
  } catch (x) {
    console.error("e-mail não foi: " + x);
    travado(function () { CacheService.getScriptCache().remove("c:" + conta.uid); return {}; });
    return responder({ ok: false, erro: /limit|quota|cota|too many/i.test(String(x)) ? "cota" : "envio" });
  }
  return responder({ ok: true, email: esconder(conta.email), vale: VALE });
}

// abrir o endereço no navegador mostra que o serviço está no ar
function doGet() {
  return responder({ ok: true, servico: "deadzone-codigo" });
}

function responder(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}

// um pedido por vez mexe no cache (dois pedidos juntos não passam dos limites)
function travado(f) {
  var trava = LockService.getScriptLock();
  if (!trava.tryLock(15000)) return { ok: false, erro: "ocupado" };
  try {
    return f();
  } finally {
    trava.releaseLock();
  }
}

// de quem é o token: {uid, email} da conta (o Firebase confere a assinatura e a validade), ou null
function quem(token) {
  if (token.length < 100 || token.length > 4096) return null;
  var r = UrlFetchApp.fetch("https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=" + CHAVE, {
    method: "post",
    contentType: "application/json",
    payload: JSON.stringify({ idToken: token }),
    muteHttpExceptions: true,
  });
  if (r.getResponseCode() !== 200) return null;
  var u = null;
  try {
    u = (JSON.parse(r.getContentText()).users || [])[0];
  } catch (x) {
    return null;
  }
  if (!u || !u.localId) return null;
  var email = String(u.email || "");
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email) || u.emailVerified !== true) return null;
  return { uid: String(u.localId), email: email };
}

function agora() {
  return Math.floor(Date.now() / 1000);
}

function ler(k) {
  var v = CacheService.getScriptCache().get(k);
  if (!v) return null;
  try {
    return JSON.parse(v);
  } catch (x) {
    return null;
  }
}

function gravar(k, o, segundos) {
  CacheService.getScriptCache().put(k, JSON.stringify(o), Math.max(1, Math.min(21600, Math.ceil(segundos))));
}

// confere os limites e guarda o código novo (o e-mail sai depois, fora da trava)
function reservar(conta) {
  var t = agora();
  var k = "c:" + conta.uid;
  var kh = "h:" + conta.uid;
  var atual = ler(k);
  if (atual && t - atual.t < ESPERA) return { ok: false, erro: "espere", s: ESPERA - (t - atual.t) };
  var hora = ler(kh);
  if (!hora || t - hora.ini >= 3600) hora = { ini: t, c: 0 };
  if (hora.c >= POR_HORA) return { ok: false, erro: "limite", s: 3600 - (t - hora.ini) };
  if (MailApp.getRemainingDailyQuota() < 1) return { ok: false, erro: "cota" };
  var codigo = sortear();
  hora.c += 1;
  gravar(kh, hora, 3600 - (t - hora.ini));
  gravar(k, { h: resumo(conta.uid, codigo), t: t, x: t + VALE, n: TENTATIVAS }, VALE + ESPERA);
  return { ok: true, codigo: codigo };
}

function conferir(conta, codigo) {
  var t = agora();
  var k = "c:" + conta.uid;
  var atual = ler(k);
  if (!atual || t > atual.x) return { ok: false, erro: "vencido" };
  if (atual.n <= 0) return { ok: false, erro: "tentativas" };
  if (!/^\d{6}$/.test(codigo)) return { ok: false, erro: "codigo", resta: atual.n };
  if (resumo(conta.uid, codigo) === atual.h) {
    CacheService.getScriptCache().remove(k);   // vale uma vez só
    return { ok: true };
  }
  atual.n -= 1;
  gravar(k, atual, atual.x - t + ESPERA);       // com 0 tentativas fica guardado: segura o próximo pedido pela ESPERA
  return atual.n > 0 ? { ok: false, erro: "codigo", resta: atual.n } : { ok: false, erro: "tentativas" };
}

// 6 números sorteados (UUID aleatório do Google; 32 bits por vez, sem os números do fim que deixariam alguns códigos
// mais comuns que outros)
function sortear() {
  for (;;) {
    var n = parseInt(Utilities.getUuid().replace(/-/g, "").slice(0, 8), 16);
    if (n < 4294000000) return ("00000" + (n % 1000000)).slice(-6);
  }
}

function resumo(uid, codigo) {
  return Utilities.base64Encode(Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, uid + ":" + codigo,
    Utilities.Charset.UTF_8));
}

// "ana.souza@gmail.com" -> "an•••@gmail.com"
function esconder(email) {
  var i = email.lastIndexOf("@");
  var nome = email.slice(0, i);
  return nome.slice(0, nome.length <= 2 ? 1 : 2) + "•••" + email.slice(i);
}

function mandar(email, codigo) {
  var texto = "Seu código do DEADZONE: " + codigo + "\n\n" +
    "Digite esses 6 números no jogo. O código vale por 10 minutos e só funciona uma vez.\n\n" +
    "Não foi você que pediu? Alguém pode estar tentando entrar na sua conta: não passe este código para ninguém.";
  var html = modelo().split("{{CODIGO}}").join(codigo);
  for (var i = 0; i < 6; i++) html = html.split("{{D" + (i + 1) + "}}").join(codigo.charAt(i));
  MailApp.sendEmail({ to: email, subject: codigo + " é o seu código do DEADZONE", body: texto, htmlBody: html, name: "DEADZONE" });
}

// o visual do e-mail: o do site do jogo (guardado no cache por um tempo) ou, se o site falhar, o simples daqui
function modelo() {
  var cache = CacheService.getScriptCache();
  var m = cache.get("modelo");
  if (m) return m === "-" ? modeloSimples() : m;
  m = "";
  try {
    var r = UrlFetchApp.fetch(MODELO_URL, { muteHttpExceptions: true });
    var t = r.getResponseCode() === 200 ? String(r.getContentText()) : "";
    var tem = t.length < 60000 && t.indexOf("{{CODIGO}}") >= 0;
    for (var i = 1; i <= 6; i++) tem = tem && t.indexOf("{{D" + i + "}}") >= 0;
    if (tem) m = t;
  } catch (x) {
    console.error("visual do e-mail não veio do site: " + x);
  }
  cache.put("modelo", m || "-", m ? MODELO_CACHE : 300);   // site fora do ar: tenta de novo daqui a 5 minutos
  return m || modeloSimples();
}

function modeloSimples() {
  var f = "font-family:Arial,Helvetica,sans-serif;";
  return '<div style="background-color:#0b0d10;padding:24px 10px;' + f + '">' +
    '<div style="max-width:460px;margin:0 auto;background-color:#14171c;border:1px solid #2a2f37;' +
    'border-top:5px solid #e01a1f;border-radius:12px;padding:24px 16px;text-align:center;color:#e9ecef">' +
    '<div style="font-size:28px;line-height:1.2;font-weight:900;font-style:italic;color:#ffffff">DEADZONE</div>' +
    '<div style="font-size:18px;line-height:1.4;font-weight:700;color:#ffffff;padding-top:16px">Seu código para entrar ' +
    "no jogo</div>" +
    '<div style="margin:16px auto 0;padding:14px 8px 14px 16px;max-width:280px;background-color:#0b0d11;' +
    'border:2px solid #e01a1f;border-radius:12px;font-size:34px;line-height:1.2;font-weight:800;letter-spacing:8px;' +
    'color:#ffffff">{{CODIGO}}</div>' +
    '<div style="font-size:14px;line-height:1.5;color:#c3c8cf;padding-top:14px">Digite esses 6 números no jogo. ' +
    "O código vale por 10 minutos e só funciona uma vez.</div>" +
    '<div style="font-size:13px;line-height:1.5;color:#9aa1aa;padding-top:14px">Não foi você que pediu? Alguém pode ' +
    "estar tentando entrar na sua conta: não passe este código para ninguém.</div>" +
    "</div></div>";
}

// ---------------- equipe (app DZ Painel) ----------------
var PROJETO = "deadzone-dc8f2";
var FS = "https://firestore.googleapis.com/v1/projects/" + PROJETO + "/databases/(default)/documents/";
var LINGUAS = { pt: 1, en: 1, es: 1, fr: 1, id: 1, ru: 1, tr: 1, vi: 1 };   // as línguas do jogo

// o token é da equipe? O Firestore confere a assinatura, a validade, a conta e o celular ligado ao painel: só a equipe
// pode ler painel/ok (o documento nem precisa existir: 404 também quer dizer que a leitura foi permitida)
function equipe(token) {
  if (token.length < 100 || token.length > 4096) return false;
  var r = UrlFetchApp.fetch(FS + "painel/ok", {
    headers: { Authorization: "Bearer " + token },
    muteHttpExceptions: true,
  });
  var c = r.getResponseCode();
  return c === 200 || c === 404;
}

// traduz de 1 a 20 textos para a língua "para" (de "de", ou descobre sozinho quando vem vazio)
function traduzir(q) {
  var textos = q.textos;
  var para = String(q.para || "");
  var de = String(q.de || "");
  if (!Array.isArray(textos) || textos.length < 1 || textos.length > 20) return { ok: false, erro: "pedido" };
  if (!LINGUAS[para] || (de !== "" && !LINGUAS[de])) return { ok: false, erro: "pedido" };
  var saida = [];
  try {
    for (var i = 0; i < textos.length; i++) {
      var t = String(textos[i] == null ? "" : textos[i]);
      if (t.length > 5000) return { ok: false, erro: "pedido" };
      saida.push(t.trim() === "" || de === para ? t : limpar(LanguageApp.translate(t, de, para)));
    }
  } catch (x) {
    console.error("tradução não foi: " + x);
    return { ok: false, erro: /limit|quota|cota|too many|invoked/i.test(String(x)) ? "cota" : "traducao" };
  }
  return { ok: true, textos: saida };
}

// a tradução às vezes volta com códigos de HTML (&#39; &quot;): devolve o texto normal
function limpar(s) {
  return String(s)
    .replace(/&#(\d+);/g, function (m, n) { return String.fromCharCode(+n); })
    .replace(/&quot;/g, '"').replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&");
}

// e-mail da equipe para um jogador (o painel já manda o texto na língua do jogador)
function emailEquipe(q) {
  var para = String(q.para || "").trim();
  var assunto = String(q.assunto || "").trim();
  var texto = String(q.texto || "").trim();
  if (para.length > 254 || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(para)) return { ok: false, erro: "pedido" };
  if (assunto.length < 1 || assunto.length > 150 || texto.length < 1 || texto.length > 5000) {
    return { ok: false, erro: "pedido" };
  }
  if (MailApp.getRemainingDailyQuota() < 1) return { ok: false, erro: "cota" };
  try {
    MailApp.sendEmail({ to: para, subject: assunto, body: texto + "\n\nDEADZONE", htmlBody: htmlEquipe(assunto, texto),
      name: "DEADZONE" });
  } catch (x) {
    console.error("e-mail da equipe não foi: " + x);
    return { ok: false, erro: /limit|quota|cota|too many/i.test(String(x)) ? "cota" : "envio" };
  }
  return { ok: true, resta: MailApp.getRemainingDailyQuota() };
}

function htmlEquipe(assunto, texto) {
  var f = "font-family:Arial,Helvetica,sans-serif;";
  return '<div style="background-color:#0b0d10;padding:24px 10px;' + f + '">' +
    '<div style="max-width:520px;margin:0 auto;background-color:#14171c;border:1px solid #2a2f37;' +
    'border-top:5px solid #e01a1f;border-radius:12px;padding:24px 20px;color:#e9ecef">' +
    '<div style="font-size:26px;line-height:1.2;font-weight:900;font-style:italic;color:#ffffff;text-align:center">' +
    "DEADZONE</div>" +
    '<div style="font-size:17px;line-height:1.4;font-weight:700;color:#ffffff;padding-top:18px">' + escapar(assunto) +
    "</div>" +
    '<div style="font-size:15px;line-height:1.6;color:#d5d9de;padding-top:12px">' +
    escapar(texto).replace(/\r?\n/g, "<br>") + "</div>" +
    '<div style="height:3px;width:48px;background-color:#e01a1f;margin-top:22px"></div>' +
    "</div></div>";
}

function escapar(s) {
  return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// rode esta função uma vez no editor (botão Executar) para o Google pedir a permissão de mandar e-mails
function autorizar() {
  console.log("E-mails que ainda dá para mandar hoje: " + MailApp.getRemainingDailyQuota());
}
