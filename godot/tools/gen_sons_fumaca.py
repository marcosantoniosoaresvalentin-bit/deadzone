"""Som da granada de fumaça, feito do zero (síntese em código, nada gravado nem baixado).
  fumaca_jato  a espoleta estoura (estalo seco e a lata tinindo), a carga pega (sopro grave) e a fumaça jorra pelos
               furos da tampa num chiado forte que oscila com a turbulência e estala de leve; depois a pressão cai,
               o chiado fica mais escuro, engasga em lufadas e some: ~11,5 s e toca UMA vez (nada de repetir em laço)
uso: python3 tools/gen_sons_fumaca.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from gen_sons_remedio import SR, t_axis, band, modes, click, env_ad, save

rng = np.random.default_rng(41)

def smooth_noise(n, rate, lo=0.0, hi=1.0):
    """variação lenta: pontos ao acaso a cada 1/rate s, ligados por curva suave (cosseno)"""
    k = max(2, int(n / SR * rate) + 3)
    pts = rng.uniform(lo, hi, k)
    x = np.arange(n) / SR * rate
    i = np.floor(x).astype(int)
    f = x - i
    f = (1 - np.cos(f * np.pi)) * 0.5
    return pts[i] * (1 - f) + pts[i + 1] * f

def ramp(t, a, b):
    """0 antes de a, 1 depois de b, suave no meio"""
    x = np.clip((t - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)

def fumaca_jato():
    D = 11.6
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)

    # ---- espoleta: estalo seco (pólvora da espoleta) + baque grave + a lata tinindo ----
    T0 = 0.02
    y += click(D, T0, 0.0035, 1.0, 180, 6000)
    y += click(D, T0 + 0.0015, 0.0012, 0.55, 2500, 14000)
    tt = np.clip(t - T0, 0, None)
    y += 0.55 * np.sin(2 * np.pi * (95 + 60 * np.exp(-tt / 0.01)) * tt) * np.exp(-tt / 0.045) * (t >= T0)
    y += modes(D, T0, [1720, 2890, 4130, 5980, 7650], [0.06, 0.045, 0.03, 0.02, 0.012],
               [0.16, 0.13, 0.09, 0.06, 0.035], 0.02)

    # ---- a carga pega: sopro grave e abafado que cresce até virar o jato ----
    T1 = 0.11
    whoomp = band(rng.normal(0, 1, n), 60, 900) * env_ad(t, T1, 0.035, 0.32) * 1.9
    y += whoomp

    # ---- o jato: três faixas de ruído (agudo, médio e o ronco do gás) que mudam com o tempo ----
    agudo = band(rng.normal(0, 1, n), 2400, 11000)
    medio = band(rng.normal(0, 1, n), 650, 3200)
    ronco = band(rng.normal(0, 1, n), 80, 520)
    for x in (agudo, medio, ronco):
        x /= np.sqrt(np.mean(x * x)) + 1e-9

    # nível: sobe rápido, um pico de pressão no começo, segura (enfraquecendo devagar) e cai até sumir
    sobe = 1 - np.exp(-np.clip(t - 0.16, 0, None) / 0.09)
    pico = 1 + 0.32 * np.exp(-np.clip(t - 0.45, 0, None) / 0.7) * ramp(t, 0.16, 0.45)
    segura = 1 - 0.14 * ramp(t, 0.6, 6.6)
    cai = 1 - ramp(t, 6.6, 11.35)
    nivel = sobe * pico * segura * (cai ** 0.9) * (t >= 0.16)

    # turbulência: tremida rápida + rajadas lentas (o jato nunca sai igual)
    turb = smooth_noise(n, 38, 0.78, 1.18) * smooth_noise(n, 7, 0.86, 1.12) * smooth_noise(n, 1.3, 0.9, 1.08)

    # no fim a pressão cai e o jato engasga: lufadas cada vez mais espaçadas
    gate = np.ones(n)
    tp = 7.0
    while tp < 11.2:
        k = ramp(np.array([tp]), 7.0, 10.8)[0]          # 0..1 o quanto já engasgou
        gap = rng.uniform(0.12, 0.3) + 0.35 * k
        dur = rng.uniform(0.18, 0.34) * (1 - 0.45 * k)
        m = (t >= tp) & (t < tp + gap)
        ph = (t[m] - tp) / gap
        g = np.where(ph < dur / gap, 1.0, 0.0)
        lufada = np.clip(np.sin(np.clip(ph / (dur / gap), 0, 1) * np.pi), 0, 1) ** 0.6 * g
        fundo = 0.55 * (1 - k) + 0.12
        gate[m] = fundo + (1 - fundo) * lufada
        tp += gap
    gate[t >= 11.2] = 0

    # brilho: o chiado começa claro e escurece conforme a pressão cai
    brilho = 1 - 0.75 * ramp(t, 5.8, 11.0)
    mix = agudo * (0.72 * brilho) + medio * (0.42 + 0.3 * (1 - brilho)) + ronco * (0.30 + 0.25 * np.exp(-np.clip(t - 0.2, 0, None) / 1.2))
    y += mix * nivel * turb * gate * 0.36

    # estalinhos da carga queimando (mais no começo)
    tc = 0.3
    while tc < 10.5:
        dens = 9 * (1 - ramp(np.array([tc]), 4.0, 10.5)[0]) + 1.5
        tc += rng.exponential(1 / dens)
        if tc >= 10.5:
            break
        a = rng.uniform(0.04, 0.16) * (1 - 0.6 * ramp(np.array([tc]), 6.0, 10.5)[0])
        y += click(D, tc, rng.uniform(0.0004, 0.0016), a, 1200, 9500)

    # um assobio fraco dos furos (dá a cara de "jato"), oscilando com a pressão
    f_ass = 3150 + 220 * smooth_noise(n, 2.2, -1, 1)
    ass = np.sin(2 * np.pi * np.cumsum(f_ass) / SR) * smooth_noise(n, 9, 0.2, 1.0)
    y += ass * nivel * gate * 0.022 * ramp(t, 0.3, 1.0)

    save("fumaca_jato", y, 0.92)
    return y

if __name__ == "__main__":
    fumaca_jato()
