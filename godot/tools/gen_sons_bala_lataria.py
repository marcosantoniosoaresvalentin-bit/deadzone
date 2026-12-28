"""Som da bala batendo na lataria dos veículos (carro, moto, helicóptero, ultraleve), feito do zero
(síntese em código, nada gravado nem baixado).
  bala_lataria_1..3  o tiro acerta a chapa: estalo seco do impacto, o "tchang" curto da chapa de aço vibrando
                     (modos inarmônicos de placa fina, cada um em par levemente desafinado: o batimento do metal),
                     o baque grave da chapa afundando e o chiado da lataria tremendo
  bala_lataria_4     o mesmo com o zunido da bala ricocheteando
uso: python3 tools/gen_sons_bala_lataria.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gen_sons_remedio as R
from gen_sons_remedio import SR, t_axis, band, click, env_ad

VEIC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "veiculos")
# razões dos modos de uma placa fina presa nas bordas (não são harmônicos: é o que faz soar "metal")
PLACA = [1.0, 1.594, 2.136, 2.653, 2.918, 3.501, 4.153, 4.601, 5.199, 6.07, 6.94, 7.88]

def chapa(D, at, f0, ring, rng, brilho=1.0):
    t = t_axis(D)
    y = np.zeros_like(t)
    m = t >= at
    tt = t[m] - at
    for k, r in enumerate(PLACA):
        f = f0 * r * (1 + rng.uniform(-0.015, 0.015))
        if f > 15000:
            break
        # bala é um golpe pontual e muito rápido: os modos altos saem fortes (som brilhante)
        a = (0.85 ** k) * (0.55 + 0.45 * brilho) * rng.uniform(0.7, 1.15)
        d = ring * (0.92 ** k) * rng.uniform(0.8, 1.2)
        det = rng.uniform(0.002, 0.006)
        for s in (-1, 1):
            y[m] += 0.5 * a * np.sin(2 * np.pi * f * (1 + s * det) * tt + rng.uniform(0, 6.28)) * np.exp(-tt / d)
    return y

def impacto(semente, f0, ring, baque_f, peso, rico=False):
    rng = np.random.default_rng(semente)
    R.rng = rng
    D = 0.75 if rico else 0.5
    t = t_axis(D)
    at = 0.003
    # 1) o estalo do impacto (bem curto, muito agudo) + a pancada de pressão por baixo
    y = click(D, at, 0.0009, 1.0, 2200, 16000) * 1.0
    y += click(D, at, 0.004, 0.9, 250, 2500) * 0.9
    # o "toc" do meio: o corpo da pancada na chapa (sem ele o som fica fino, só o tinido)
    y += band(rng.normal(0, 1, len(t)), 400, 1600) * env_ad(t, at, 0.0005, 0.018) * 0.5
    # 2) a chapa vibrando
    y += chapa(D, at + 0.0004, f0, ring, rng) * 0.8
    # 3) o baque grave da chapa afundando com a pancada
    tt = np.clip(t - at, 0, None)
    y += np.where(t >= at, np.sin(2 * np.pi * baque_f * tt) * np.exp(-tt / 0.03), 0) * peso
    y += np.where(t >= at, np.sin(2 * np.pi * baque_f * 1.53 * tt + 1.1) * np.exp(-tt / 0.018), 0) * peso * 0.45
    # 4) a lataria tremendo (chiado metálico que some rápido)
    y += band(rng.normal(0, 1, len(t)), 1800, 7500) * env_ad(t, at, 0.0008, 0.045) * 0.22
    if rico:
        # 5) a bala ricocheteando: zunido que cai de tom e vai sumindo (com um tremor), começando logo depois
        a0 = at + 0.012
        tr = np.clip(t - a0, 0, None)
        dur = 0.42
        f = 3900 * (2100 / 3900) ** np.clip(tr / dur, 0, 1)
        f *= 1 + 0.012 * np.sin(2 * np.pi * 37 * tr)
        fase = 2 * np.pi * np.cumsum(f) / SR
        env = np.where(t >= a0, (1 - np.exp(-tr / 0.01)) * np.exp(-tr / 0.16), 0)
        z = np.sin(fase) + 0.25 * np.sin(2 * fase + 0.7)
        z += band(rng.normal(0, 1, len(t)), 2500, 6000) * 0.35
        y += z * env * 0.32
    # compressão suave: a pancada não fica só um pico fino (soa forte por cima do motor, como as outras batidas)
    y = y / (np.max(np.abs(y)) + 1e-9)
    return np.tanh(y * 2.2)

def main():
    os.makedirs(VEIC, exist_ok=True)
    R.OUT = VEIC
    # chapas de tamanhos diferentes: porta (mais grave), capô, para-lama/tanque (mais agudo)
    R.save("bala_lataria_1", impacto(101, 1150, 0.065, 210, 0.75), 0.9)
    R.save("bala_lataria_2", impacto(202, 1420, 0.052, 260, 0.6), 0.9)
    R.save("bala_lataria_3", impacto(303, 960, 0.078, 180, 0.85), 0.9)
    R.save("bala_lataria_4", impacto(404, 1280, 0.06, 230, 0.65, True), 0.9)

if __name__ == "__main__":
    main()
