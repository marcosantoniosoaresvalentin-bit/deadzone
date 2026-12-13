// Login do jogo: o jogo abre esta página com um código (#s=...); depois de entrar com o Google, a página grava o
// token da conta em entrada/<código> no Firestore. O jogo acha esse registro, apaga e passa a salvar o progresso.
import { CFG, FS, entrarGoogle, erroTexto } from "./fb.js";

const $ = (id) => document.getElementById(id);
const codigo = new URLSearchParams(location.hash.slice(1)).get("s") || "";
if (!/^[0-9a-f]{40}$/.test(codigo)) {
  $("msg").textContent = "Abra esta página pelo jogo: Configurações → Conta e Avisos → Entrar.";
  $("btn").hidden = true;
}

$("btn").addEventListener("click", async () => {
  const b = $("btn");
  b.disabled = true;
  $("msg").textContent = "Escolha a sua conta Google…";
  try {
    const u = await entrarGoogle();
    const tok = await u.getIdToken();
    const r = await fetch(FS + "entrada/" + codigo + "?key=" + CFG.apiKey, {
      method: "PATCH",
      headers: { "Authorization": "Bearer " + tok, "Content-Type": "application/json" },
      body: JSON.stringify({ fields: {
        r: { stringValue: u.refreshToken },
        n: { stringValue: u.displayName || "" },
        t: { timestampValue: new Date().toISOString() },
      } }),
    });
    if (!r.ok) throw new Error("não salvou (" + r.status + ")");
    b.hidden = true;
    $("msg").hidden = true;
    $("quem").textContent = u.displayName ? "Você entrou como " + u.displayName + "." : "Você entrou.";
    $("pronto").hidden = false;
  } catch (e) {
    b.disabled = false;
    $("msg").textContent = erroTexto(e);
  }
});

$("voltar").addEventListener("click", () => {
  window.close();
  setTimeout(() => { $("dica").hidden = false; }, 400);
});
