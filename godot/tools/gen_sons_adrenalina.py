"""Sons da adrenalina (caneta auto-injetora), feitos do zero (síntese em código, nada gravado nem baixado).
  adren_tampa     a tampa laranja de segurança puxada da caneta (plástico raspando e o estalo de soltar)
  adren_clique    a mola da caneta disparando na coxa (clique seco e alto, o êmbolo batendo, o tranco na calça)
  adren_coracao   o coração disparando com a adrenalina (batidas "tum-tum" cada vez mais rápidas, ~3,2 s)
uso: python3 tools/gen_sons_adrenalina.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np, os, sys

sys.path.insert(0, os.path.dirname(__file__))
import gen_sons_remedio as R            # mesmas ferramentas (faixas, ressonâncias, cliques, gravar .ogg)

SR = R.SR
rng = np.random.default_rng(23)
t_axis, band, modes, click, env_ad, save = R.t_axis, R.band, R.modes, R.click, R.env_ad, R.save

# ---------------- a tampa de segurança sai ----------------
def adren_tampa():
    D = 0.42
    t = t_axis(D)
    y = np.zeros_like(t)
    # o plástico da tampa raspa no corpo da caneta enquanto sai (chiado curto que acelera)
    pull = np.clip(t / 0.05, 0, 1) * np.clip((0.085 - t) / 0.012, 0, 1)
    y += band(rng.normal(0, 1, len(t)), 1600, 6500) * pull * 0.16
    # a trava solta: estalo duro do plástico (mais grave e encorpado que a tampa do remédio)
    at = 0.085
    y += click(D, at, 0.0016, 1.0, 600, 12000)
    y += modes(D, at, [980, 1720, 2860, 4300, 6100], [0.016, 0.012, 0.008, 0.006, 0.004],
               [0.34, 0.26, 0.16, 0.1, 0.06], 0.02)
    # o ar entrando na tampa ("fup" oco)
    y += band(rng.normal(0, 1, len(t)), 400, 2200) * env_ad(t, at, 0.003, 0.025) * 0.22
    # a tampa ainda vibra na mão (tim curto)
    y += modes(D, at + 0.012, [3500, 5200], [0.02, 0.012], [0.05, 0.03], 0.01)
    save("adren_tampa", y, 0.8)

# ---------------- a mola dispara (agulha entra) ----------------
def adren_clique():
    D = 0.55
    t = t_axis(D)
    y = np.zeros_like(t)
    # a ponta da caneta bate na calça (tranco abafado do pano e da perna)
    y += band(rng.normal(0, 1, len(t)), 90, 900) * env_ad(t, 0.0, 0.002, 0.03) * 0.55
    y += band(rng.normal(0, 1, len(t)), 900, 4000) * env_ad(t, 0.0, 0.001, 0.012) * 0.2
    # a trava solta: clique seco e alto (plástico duro e metal da mola)
    at = 0.018
    y += click(D, at, 0.001, 1.0, 1200, 15000)
    y += modes(D, at, [2150, 3420, 5100, 7300], [0.01, 0.008, 0.006, 0.004], [0.42, 0.3, 0.2, 0.12], 0.01)
    # o êmbolo corre e bate no fim (segundo clique, mais grave, logo depois)
    at2 = 0.034
    y += click(D, at2, 0.0014, 0.75, 500, 9000)
    y += modes(D, at2, [820, 1460, 2600], [0.018, 0.012, 0.008], [0.3, 0.22, 0.12], 0.02)
    # a mola de aço zune um tiquinho dentro do tubo
    y += modes(D, at, [4700, 6900, 9800], [0.06, 0.045, 0.03], [0.05, 0.035, 0.02], 0.005)
    save("adren_clique", y, 0.9)

# ---------------- o coração disparando ----------------
def thump(D, at, a, f0, dec):
    """batida grave: o "tum" do peito (fundamental baixa que cai um pouco + corpo médio para caixinha de celular)"""
    t = t_axis(D)
    y = np.zeros_like(t)
    m = t >= at
    tt = t[m] - at
    f = f0 * (1.0 + 0.35 * np.exp(-tt / 0.02))                 # a pancada começa mais aguda e assenta
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = (1 - np.exp(-tt / 0.004)) * np.exp(-tt / dec)
    y[m] += a * np.sin(ph) * env
    y[m] += a * 0.45 * np.sin(2.03 * ph + 0.7) * env * np.exp(-tt / (dec * 0.6))   # corpo (aparece no celular)
    y[m] += a * 0.18 * np.sin(3.1 * ph + 1.3) * env * np.exp(-tt / (dec * 0.4))
    y += band(rng.normal(0, 1, len(t)), 60, 420) * env_ad(t, at, 0.003, dec * 0.5) * a * 0.25
    return y

def adren_coracao():
    D = 3.3
    t = t_axis(D)
    y = np.zeros_like(t)
    # tum-tum: 78 bpm subindo até ~150 bpm, cada vez mais forte; o "dub" vem logo depois do "lub"
    tt = 0.03
    k = 0
    while tt < D - 0.25:
        p = min(1.0, tt / 2.4)
        bpm = 78 + 72 * p ** 1.3
        a = 0.55 + 0.45 * p
        y += thump(D, tt, a, 52 + 8 * p, 0.075)
        y += thump(D, tt + 0.13 - 0.035 * p, a * 0.62, 66 + 10 * p, 0.055)
        tt += 60.0 / bpm
        k += 1
    # o sangue correndo nos ouvidos (chiado grave que pulsa junto)
    rush = band(rng.normal(0, 1, len(t)), 80, 500) * (0.04 + 0.05 * np.clip(t / 2.4, 0, 1))
    y += rush * np.clip(t / 0.4, 0, 1)
    # some no fim
    y *= np.clip((D - t) / 0.35, 0, 1)
    save("adren_coracao", y, 0.85)

if __name__ == "__main__":
    adren_tampa(); adren_clique(); adren_coracao()
