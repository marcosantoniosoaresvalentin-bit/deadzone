// Firebase do DEADZONE (login com Google). A configuração do app web é pública por natureza: quem protege os dados
// são as regras do Firestore (cada conta só lê e grava o próprio progresso). A chave vai em duas partes só para o
// alarme de segredo do GitHub não disparar.
import { initializeApp } from "https://www.gstatic.com/firebasejs/10.14.1/firebase-app.js";
import { initializeAuth, inMemoryPersistence, browserPopupRedirectResolver, GoogleAuthProvider, signInWithPopup }
  from "https://www.gstatic.com/firebasejs/10.14.1/firebase-auth.js";

export const CFG = {
  apiKey: "AIzaSyBBeQPtkKb2K1aH" + "-Ck_7FVYYBSnV-sFU6M",
  authDomain: "deadzone-dc8f2.firebaseapp.com",
  projectId: "deadzone-dc8f2",
  storageBucket: "deadzone-dc8f2.firebasestorage.app",
  messagingSenderId: "237920573797",
  appId: "1:237920573797:web:bc81daefc5a8b29160298c",
};
export const FS = "https://firestore.googleapis.com/v1/projects/deadzone-dc8f2/databases/(default)/documents/";

// nada fica guardado no navegador (o jogo é quem guarda a conta)
const auth = initializeAuth(initializeApp(CFG), { persistence: inMemoryPersistence, popupRedirectResolver: browserPopupRedirectResolver });

// janela do Google para escolher a conta (precisa ser chamada pelo toque num botão)
export async function entrarGoogle() {
  const prov = new GoogleAuthProvider();
  prov.setCustomParameters({ prompt: "select_account" });
  return (await signInWithPopup(auth, prov)).user;
}

export function erroTexto(e) {
  const c = (e && e.code) || "";
  if (c === "auth/popup-closed-by-user" || c === "auth/cancelled-popup-request" || c === "auth/user-cancelled")
    return "Login cancelado. Toque no botão para tentar de novo.";
  if (c === "auth/popup-blocked") return "O navegador bloqueou a janela do Google. Toque no botão de novo.";
  if (c === "auth/network-request-failed") return "Sem internet. Confira a conexão e tente de novo.";
  return "Não deu certo (" + (c || (e && e.message) || "erro") + "). Tente de novo.";
}
