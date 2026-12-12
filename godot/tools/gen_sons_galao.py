"""Sons do galão de combustível, feitos do zero (síntese em código, nada gravado nem baixado).
  galao_abastecer  abre a trava da tampa (estalo de metal e o vapor escapando), despeja (líquido escorrendo pelo bico,
                   golfadas de ar entrando no galão, o tanque enchendo) e fecha a tampa: 5 s (o tempo de usar o galão)
  galao_chao       galão de metal vazio batendo no chão (chapa oca que ressoa grave, alças batendo)
uso: python3 tools/gen_sons_galao.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from gen_sons_remedio import SR, t_axis, band, modes, click, env_ad, save

rng = np.random.default_rng(23)

def smooth_noise(n, rate, lo=0.0, hi=1.0):
    """ruído lento (variação de volume do jorro): pontos ao acaso a cada 1/rate s, interpolados"""
    k = max(2, int(n / SR * rate) + 2)
    pts = rng.uniform(lo, hi, k)
    return np.interp(np.arange(n) / SR * rate, np.arange(k), pts)

def glug(D, at, f0, a, dur):
    """golfada: bolha de ar subindo pelo bico (tom que sobe rápido e some)"""
    t = t_axis(D)
    y = np.zeros_like(t)
    m = (t >= at) & (t < at + dur * 4)
    tt = t[m] - at
    f = f0 * (1 + 1.6 * tt / dur)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y[m] = a * np.sin(ph + rng.uniform(0, 6.28)) * (1 - np.exp(-tt / 0.003)) * np.exp(-tt / (dur * 0.6))
    return y

def metal_clack(D, at, a, base=1.0):
    """trava de metal da tampa batendo"""
    y = click(D, at, 0.0012, a, 900, 12000)
    y += modes(D, at, [1850 * base, 2900 * base, 4300 * base, 6100 * base], [0.03, 0.022, 0.014, 0.009],
               [0.35 * a, 0.25 * a, 0.16 * a, 0.08 * a], 0.02)
    return y

# ---------------- abastecendo ----------------
def galao_abastecer():
    D = 5.0
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    # mãos pegando e virando o galão (roupa e a chapa raspando de leve)
    y += band(rng.normal(0, 1, n), 900, 6000) * env_ad(t, 0.0, 0.05, 0.25) * 0.12
    y += modes(D, 0.18, [210, 330, 520], [0.12, 0.09, 0.06], [0.08, 0.06, 0.04], 0.02)
    # trava da tampa abrindo: estalo, a tampa batendo para trás e o vapor saindo
    y += metal_clack(D, 0.42, 0.9)
    y += metal_clack(D, 0.47, 0.45, 0.85)
    y += band(rng.normal(0, 1, n), 2500, 9500) * env_ad(t, 0.43, 0.004, 0.16) * 0.22
    # jorro: começa forte quando o galão inclina, oscila (golfadas) e afina no fim
    pour = np.clip((t - 0.85) / 0.25, 0, 1) * np.clip((4.35 - t) / 0.35, 0, 1)
    wob = smooth_noise(n, 9.0, 0.55, 1.0) * (0.85 + 0.15 * np.sin(2 * np.pi * 3.1 * t))
    stream = band(rng.normal(0, 1, n), 260, 2600) * 0.55 + band(rng.normal(0, 1, n), 2200, 6500) * 0.12
    y += stream * pour * wob * 0.5
    # o tanque enchendo: o tom do líquido caindo lá dentro sobe aos poucos
    fill = np.clip((t - 0.9) / 3.4, 0, 1)
    hum_f = 230 + 170 * fill
    hum = np.sin(2 * np.pi * np.cumsum(hum_f) / SR) * band(rng.normal(0, 1, n), 1, 40) * 6.0
    y += hum * pour * 0.05
    # golfadas de ar entrando no galão (glub glub)
    tt = 1.0
    while tt < 4.2:
        f0 = rng.uniform(170, 260) * (1 + 0.35 * (tt - 1.0) / 3.2)
        y += glug(D, tt, f0, rng.uniform(0.25, 0.45), rng.uniform(0.035, 0.06))
        if rng.random() < 0.45:
            y += glug(D, tt + rng.uniform(0.04, 0.08), f0 * rng.uniform(1.15, 1.4), rng.uniform(0.12, 0.25), 0.03)
        tt += rng.uniform(0.24, 0.42)
    # últimos pingos
    for at in [4.38, 4.47, 4.53, 4.6]:
        y += glug(D, at, rng.uniform(700, 1100), rng.uniform(0.06, 0.12), 0.012)
    # tampa fechando
    y += metal_clack(D, 4.72, 0.8, 0.95)
    y += modes(D, 4.74, [210, 330], [0.08, 0.05], [0.06, 0.04], 0.02)
    save("galao_abastecer", y, 0.75)

# ---------------- galão vazio no chão ----------------
def galao_chao():
    D = 0.8
    t = t_axis(D)
    y = np.zeros_like(t)
    # bate de quina: estalo da chapa e o baque grave
    y += click(D, 0.0, 0.0015, 1.0, 400, 9000)
    y += band(rng.normal(0, 1, len(t)), 60, 320) * env_ad(t, 0.0, 0.001, 0.025) * 0.6
    # chapa oca vibrando (o ar dentro do galão vazio ressoa grave)
    body = [168, 247, 362, 515, 702, 951, 1290, 1760, 2380]
    dec = [0.16, 0.14, 0.12, 0.1, 0.08, 0.065, 0.05, 0.035, 0.022]
    amp = [0.34, 0.32, 0.3, 0.28, 0.24, 0.2, 0.14, 0.1, 0.06]
    y += modes(D, 0.0, body, dec, amp, 0.03)
    # quica e assenta (batidas menores)
    for at, a in [(0.14, 0.45), (0.23, 0.22), (0.29, 0.1)]:
        y += click(D, at, 0.001, a, 500, 9000)
        y += modes(D, at, body[:6], [d * 0.7 for d in dec[:6]], [x * a for x in amp[:6]], 0.04)
    # alças e a trava da tampa chacoalhando
    for at in [0.012, 0.02, 0.15, 0.16, 0.24]:
        y += click(D, at + rng.uniform(0, 0.004), 0.0005, rng.uniform(0.1, 0.25), 2500, 12000)
    save("galao_chao", y, 0.85)

if __name__ == "__main__":
    galao_abastecer(); galao_chao()
