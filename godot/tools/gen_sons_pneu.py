"""Sons do pneu do buggy, feitos do zero (síntese em código, nada gravado nem baixado).
  pneu_estouro  (veiculos) o tiro fura o pneu: estalo seco da borracha rasgando, o baque grave do ar saindo de uma
                vez, o chiado que vai sumindo e os pedaços batendo na lataria
  aro_raspando  (veiculos, em laço) o aro de metal arrastando no asfalto: raspado áspero que pulsa a cada volta
                da roda, com o guincho do metal
  pneu_trocar   (armas: som de usar o item, 7 s) trocando o pneu: chave de catraca soltando a roda, o aro
                batendo no chão, o pneu novo encaixando (borracha batendo e o ar entrando) e a catraca apertando
uso: python3 tools/gen_sons_pneu.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import os, sys, wave, tempfile, subprocess
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gen_sons_remedio as R
from gen_sons_remedio import SR, t_axis, band, modes, click, env_ad

rng = np.random.default_rng(41)
VEIC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "veiculos")
ARMAS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "armas")

def save(pasta, name, y, peak=0.9):
    R.OUT = pasta
    R.save(name, y, peak)

def save_laco(pasta, name, y, peak=0.8):
    """som em laço: sem o fade do fim (o começo já foi misturado com o fim, a emenda não aparece)"""
    y = y - np.mean(y)
    y = y / (np.max(np.abs(y)) + 1e-9) * peak
    pcm = (y * 32767).astype(np.int16)
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    out = os.path.abspath(os.path.join(pasta, name + ".ogg"))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", out], check=True)
    os.remove(tmp)
    print(name, round(len(y) / SR, 2), "s ->", out)

def lento(n, rate, lo, hi):
    """variação lenta ao acaso (pontos a cada 1/rate s, interpolados)"""
    k = max(2, int(n / SR * rate) + 2)
    pts = rng.uniform(lo, hi, k)
    return np.interp(np.arange(n) / SR * rate, np.arange(k), pts)

# ---------------- estouro ----------------
def pneu_estouro():
    D = 1.6
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    # estalo: a borracha rasgando (ruído largo bem curto e forte)
    y += click(D, 0.0, 0.004, 1.6, 300, 14000)
    y += band(rng.normal(0, 1, n), 1200, 9000) * env_ad(t, 0.0, 0.0005, 0.018) * 1.1
    # baque: o ar saindo de uma vez (grave que cai rápido)
    f = 95 * np.exp(-t / 0.12) + 38
    y += np.sin(2 * np.pi * np.cumsum(f) / SR) * env_ad(t, 0.0, 0.002, 0.11) * 1.3
    y += band(rng.normal(0, 1, n), 40, 260) * env_ad(t, 0.0, 0.002, 0.08) * 1.2
    # chiado do ar escapando pelo rasgo: forte no começo e sumindo, com a fenda batendo (pulsa)
    hiss = band(rng.normal(0, 1, n), 1800, 9500) * 0.55 + band(rng.normal(0, 1, n), 500, 1800) * 0.25
    flap = 0.75 + 0.25 * np.sin(2 * np.pi * (22 - 8 * t) * t)
    y += hiss * env_ad(t, 0.02, 0.01, 0.45) * flap * 0.55
    # pedaços de borracha batendo na lataria e no chão
    for at in rng.uniform(0.08, 0.7, 9):
        a = rng.uniform(0.12, 0.35)
        y += click(D, at, 0.0025, a, 150, 3500)
        y += modes(D, at, [rng.uniform(180, 320), rng.uniform(420, 700)], [0.03, 0.02], [a * 0.3, a * 0.15], 0.0)
    # a lataria vibra com a pancada
    y += modes(D, 0.0, [143, 211, 367, 590], [0.18, 0.14, 0.1, 0.07], [0.12, 0.1, 0.07, 0.04], 0.02)
    save(VEIC, "pneu_estouro", y, 0.95)

# ---------------- aro raspando (laço) ----------------
def aro_raspando():
    L = 2.4                     # laço
    X = 0.25                    # mistura da emenda
    D = L + X
    t = t_axis(D)
    n = len(t)
    # raspado: ruído áspero (médio e agudo), com a aspereza mudando a cada pouco
    grit = band(rng.normal(0, 1, n), 900, 7500) * lento(n, 30, 0.45, 1.0)
    low = band(rng.normal(0, 1, n), 120, 700) * lento(n, 14, 0.4, 1.0)
    # pulsa a cada volta da roda (o aro amassado bate no chão) e com os pedregulhos
    volta = 0.7 + 0.3 * np.abs(np.sin(2 * np.pi * 6.25 * t))
    y = grit * volta * 0.6 + low * 0.45
    # guincho do metal: parciais que variam um pouco
    for f0, a in [(2350, 0.06), (3180, 0.05), (4420, 0.035), (5900, 0.02)]:
        f = f0 * (1 + 0.015 * np.sin(2 * np.pi * rng.uniform(0.5, 1.8) * t + rng.uniform(0, 6)))
        y += np.sin(2 * np.pi * np.cumsum(f) / SR) * a * lento(n, 6, 0.2, 1.0)
    # estalidos de metal batendo
    for at in np.arange(0.03, D, 0.16) + rng.uniform(0, 0.08, len(np.arange(0.03, D, 0.16))):
        y += click(D, at, 0.0008, rng.uniform(0.15, 0.4), 2000, 12000)
    # emenda: o fim (X segundos) é misturado no começo
    m = int(X * SR)
    k = int(L * SR)
    out = y[:k].copy()
    w = np.linspace(0, 1, m)
    out[:m] = y[:m] * w + y[k:k + m] * (1 - w)
    save_laco(VEIC, "aro_raspando", out, 0.8)

# ---------------- trocando o pneu (7 s) ----------------
def catraca(D, at, dur, rate, a):
    """chave de catraca: cliques metálicos rápidos"""
    y = np.zeros(int(D * SR))
    tt = at
    while tt < at + dur:
        aa = a * rng.uniform(0.7, 1.0)
        y += click(D, tt, 0.0006, aa, 2500, 12000)
        y += modes(D, tt, [3100, 4700, 6900], [0.006, 0.004, 0.003], [aa * 0.35, aa * 0.25, aa * 0.12], 0.04)
        tt += 1.0 / rate * rng.uniform(0.85, 1.15)
    return y

def clank(D, at, a, base=1.0):
    """peça de metal batendo (aro, chave)"""
    y = click(D, at, 0.0015, a, 600, 11000)
    y += modes(D, at, [620 * base, 1180 * base, 1910 * base, 2840 * base, 4100 * base], [0.09, 0.07, 0.05, 0.035, 0.02],
               [0.3 * a, 0.25 * a, 0.18 * a, 0.12 * a, 0.06 * a], 0.03)
    return y

def borracha(D, at, a):
    """pneu batendo (borracha cheia: baque surdo)"""
    t = t_axis(D)
    n = len(t)
    y = band(rng.normal(0, 1, n), 50, 420) * env_ad(t, at, 0.002, 0.06) * a
    y += modes(D, at, [92, 141, 205], [0.08, 0.06, 0.04], [0.5 * a, 0.3 * a, 0.15 * a], 0.05)
    return y

def pneu_trocar():
    D = 7.0
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    # agachando e pegando a chave
    y += band(rng.normal(0, 1, n), 600, 5000) * env_ad(t, 0.05, 0.05, 0.3) * 0.1
    y += clank(D, 0.45, 0.35, 1.3)
    # soltando as porcas (catraca em rajadas)
    for at in [0.8, 1.55, 2.25]:
        y += catraca(D, at, 0.5, 15, 0.42)
        y += clank(D, at + 0.55, 0.12, 1.6)
    # aro velho saindo e encostando no chão
    y += clank(D, 2.95, 0.55, 0.8)
    y += clank(D, 3.08, 0.25, 0.75)
    # pneu novo: borracha batendo no chão e encaixando no aro
    y += borracha(D, 3.45, 0.8)
    y += borracha(D, 3.95, 0.55)
    y += band(rng.normal(0, 1, n), 300, 3000) * env_ad(t, 3.95, 0.01, 0.35) * 0.12      # borracha raspando no aro
    # o ar entrando (chiado que muda de tom)
    air = band(rng.normal(0, 1, n), 2500, 8000) * np.clip((t - 4.25) / 0.1, 0, 1) * np.clip((5.15 - t) / 0.15, 0, 1)
    y += air * 0.22
    # apertando as porcas (catraca mais lenta, firme)
    for at in [5.25, 5.9]:
        y += catraca(D, at, 0.45, 11, 0.5)
    y += clank(D, 6.45, 0.45, 1.2)          # guarda a chave
    save(ARMAS, "pneu_trocar", y, 0.8)

if __name__ == "__main__":
    pneu_estouro(); aro_raspando(); pneu_trocar()
