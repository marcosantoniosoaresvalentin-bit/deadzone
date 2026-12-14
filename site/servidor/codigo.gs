/**
 * DEADZONE: serviço do código de 6 números por e-mail (Google Apps Script, app da Web).
 *
 * O jogo manda um POST com JSON {acao, token, codigo}. O token é o da conta do jogador no Firebase do jogo: o serviço
 * pergunta ao Firebase de quem ele é (accounts:lookup) e usa o e-mail da conta Google dessa pessoa. Ninguém escolhe
 * para onde o código vai.
 *   acao "enviar":   sorteia o código, manda para o e-mail da conta e responde {ok: true, email: "an•••@gmail.com"}
 *   acao "conferir": {ok: true} se o código bate (e ele deixa de valer); senão {ok: false, erro: ...}
 * Erros (o jogo mostra a mensagem certa para cada um): "conta" (token ruim ou vencido), "espere" (+ s: segundos),
 * "limite" (muitos códigos na hora), "cota" (o Google não deixa mandar mais e-mails hoje), "codigo" (+ resta),
 * "vencido", "tentativas", "envio", "ocupado", "pedido".
 * Só o resumo do código fica guardado, por 10 minutos, no cache deste script. Nada mais é guardado.
 *
 * Como publicar: veja https://marcosantoniosoaresvalentin-bit.github.io/deadzone/codigo.html
 */

// chave pública do Firebase do jogo (a mesma do site e do jogo; em duas partes só para o alarme do GitHub não disparar)
var CHAVE = "AIzaSyBBeQPtkKb2K1aH" + "-Ck_7FVYYBSnV-sFU6M";
var VALE = 600;        // segundos que o código vale
var ESPERA = 45;       // segundos entre um código e outro da mesma conta
var POR_HORA = 6;      // códigos por hora para a mesma conta
var TENTATIVAS = 5;    // tentativas erradas por código

function doPost(e) {
  var q = {};
  try {
    q = JSON.parse((e && e.postData && e.postData.contents) || "{}");
  } catch (x) {
    return responder({ ok: false, erro: "pedido" });
  }
  var acao = String(q.acao || "");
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
    "Se não foi você que pediu, alguém pode estar tentando entrar na sua conta: não passe este código para ninguém.";
  var digitos = codigo.split("").map(function (c) {
    return '<span style="display:inline-block;width:42px;height:54px;line-height:54px;margin:0 3px;background:#0f1114;' +
      'border:2px solid #3a3f48;border-radius:8px;font-size:30px;font-weight:800;color:#ffffff">' + c + "</span>";
  }).join("");
  var html =
    '<div style="background:#15171b;padding:28px 12px;font-family:Arial,Helvetica,sans-serif">' +
    '<div style="max-width:460px;margin:0 auto;background:#1d2026;border:1px solid #2c3038;border-top:5px solid #e01a1f;' +
    'border-radius:10px;padding:26px 20px;text-align:center;color:#e9ecef">' +
    '<div style="font-size:28px;font-weight:900;font-style:italic;letter-spacing:1px;color:#ffffff">DEADZONE</div>' +
    '<p style="font-size:17px;margin:18px 0 14px">Seu código para entrar no jogo:</p>' +
    '<div style="white-space:nowrap">' + digitos + "</div>" +
    '<p style="font-size:15px;color:#c3c8cf;margin:18px 0 0">Digite esses 6 números no jogo. O código vale por 10 minutos ' +
    "e só funciona uma vez.</p>" +
    '<p style="font-size:13px;color:#9aa1aa;margin:16px 0 0">Se não foi você que pediu, alguém pode estar tentando entrar ' +
    "na sua conta: não passe este código para ninguém.</p>" +
    "</div></div>";
  MailApp.sendEmail({ to: email, subject: codigo + " é o seu código do DEADZONE", body: texto, htmlBody: html, name: "DEADZONE" });
}

// rode esta função uma vez no editor (botão Executar) para o Google pedir a permissão de mandar e-mails
function autorizar() {
  console.log("E-mails que ainda dá para mandar hoje: " + MailApp.getRemainingDailyQuota());
}
