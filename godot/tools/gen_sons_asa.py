"""Sons da asa de planar (asa.gd), feitos do zero (síntese em código, nada gravado nem baixado).
  asa_abre   o tecido desenrola (sopro subindo), pega o ar num estalo seco com um baque grave e tremula
  asa_pouso  o corpo bate no chão (baque), arrasta na terra (cascalho chiando) e a asa fecha (farfalhar do pano)
  asa_vento  laço contínuo do vento rasgando no tecido (o ronco do ar e a borda da asa tremendo rápido)
uso: python3 tools/gen_sons_asa.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_sons_remedio as R

R.OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "ar")
SR = R.SR
rng = np.random.default_rng(23)

def noise(n):
    return rng.normal(0, 1, n)

def sweep_band(x, t, f0, f1, q=0.6):
    """passa-faixa que anda de f0 até f1 ao longo do tempo (blocos curtos com sobreposição)"""
    out = np.zeros_like(x)
    blk = 1024
    hop = blk // 2
    win = np.hanning(blk)
    n = len(x)
    for i in range(0, n - blk, hop):
        u = min(1.0, i / max(1, n - blk))
        fc = f0 * (f1 / f0) ** u
        seg = x[i:i + blk] * win
        out[i:i + blk] += R.band(seg, fc * (1 - q / 2), fc * (1 + q / 2)) if blk > 0 else 0
    return out

def thud(D, at, f=72.0, dec=0.08, amp=1.0):
    t = R.t_axis(D)
    tt = np.clip(t - at, 0, None)
    env = np.where(t < at, 0, np.exp(-tt / dec) * (1 - np.exp(-tt / 0.003)))
    body = np.sin(2 * np.pi * f * tt * (1 - 0.25 * np.clip(tt / 0.1, 0, 1))) + 0.5 * np.sin(2 * np.pi * f * 1.7 * tt)
    return body * env * amp

def asa_abre():
    D = 0.8
    t = R.t_axis(D)
    n = len(t)
    # 1) desenrolando: sopro de pano subindo de tom
    w = sweep_band(noise(n), t, 500, 2600, 0.9)
    w *= np.clip(t / 0.17, 0, 1) ** 1.6 * (t < 0.2) + (t >= 0.2) * np.exp(-(t - 0.2) / 0.03)
    # 2) o estalo do tecido pegando o ar: transiente seco + baque grave + corpo médio
    snap = R.click(D, 0.18, 0.004, 1.0, 900, 11000) + 0.5 * R.click(D, 0.183, 0.0025, 1.0, 2500, 14000)
    whump = thud(D, 0.178, 88.0, 0.07, 0.9) + thud(D, 0.18, 240.0, 0.03, 0.35)
    # 3) tremulando: chiado do pano batendo rápido (cada vez mais devagar) e sumindo
    fl_f = 27.0 - 9.0 * np.clip((t - 0.18) / 0.5, 0, 1)
    ph = 2 * np.pi * np.cumsum(fl_f) / SR
    am = ((0.5 + 0.5 * np.sin(ph)) ** 3)
    fl = R.band(noise(n), 350, 4200) * am * R.env_ad(t, 0.19, 0.01, 0.22)
    y = 0.55 * w / (np.max(np.abs(w)) + 1e-9) + 0.9 * snap / (np.max(np.abs(snap)) + 1e-9) + whump + 0.6 * fl / (np.max(np.abs(fl)) + 1e-9)
    R.save("asa_abre", y, 0.92)

def asa_pouso():
    D = 1.05
    t = R.t_axis(D)
    n = len(t)
    # baque do corpo (pés) e logo depois o joelho e a mão
    y = thud(D, 0.0, 66.0, 0.09, 1.0) + thud(D, 0.0, 150.0, 0.04, 0.4)
    y += 0.6 * thud(D, 0.13, 92.0, 0.06, 1.0) + 0.25 * thud(D, 0.14, 210.0, 0.03, 1.0)
    y += 0.5 * R.click(D, 0.002, 0.006, 1.0, 120, 1800)
    y += 0.25 * R.click(D, 0.132, 0.004, 1.0, 300, 3000)
    # arrastando na terra: chiado de cascalho com graozinhos estalando
    sl = R.band(noise(n), 700, 6500) * R.env_ad(t, 0.01, 0.015, 0.2)
    gr = np.zeros(n)
    for k in range(140):
        at = 0.01 + 0.42 * rng.random() ** 1.4
        gr += R.click(D, at, rng.uniform(0.0003, 0.0012), rng.uniform(0.2, 1.0) * np.exp(-at / 0.22), 1800, 12000)
    sl = 0.5 * sl / (np.max(np.abs(sl)) + 1e-9) + 0.45 * gr / (np.max(np.abs(gr)) + 1e-9)
    # a asa fechando: farfalhar de pano em alguns puxões
    rs = np.zeros(n)
    for at, a in [(0.3, 1.0), (0.43, 0.7), (0.55, 0.85), (0.7, 0.45)]:
        rs += R.band(noise(n), 1400, 8500) * R.env_ad(t, at, 0.02, 0.06) * a
    rs = rs / (np.max(np.abs(rs)) + 1e-9)
    y = y / (np.max(np.abs(y)) + 1e-9) + 0.55 * sl + 0.22 * rs
    R.save("asa_pouso", y, 0.92)

def asa_vento():
    """laço de 3 s que emenda sem costura (a tremida cabe inteira nos 3 s e o fim se mistura com o começo)"""
    L = 3.0
    X = 0.5
    D = L + X
    t = R.t_axis(D)
    n = len(t)
    ar = R.band(noise(n), 140, 2400)
    ar = ar / (np.max(np.abs(ar)) + 1e-9)
    # o ronco do ar sobe e desce devagar (rajadas): 2 ciclos em 3 s
    raj = 0.8 + 0.2 * np.sin(2 * np.pi * (2.0 / L) * t)
    # a borda do pano tremendo: 26 Hz exatos (78 batidas em 3 s) e um pouco de chiado agudo
    am = (0.55 + 0.45 * np.sin(2 * np.pi * 26.0 * t)) ** 2
    ed = R.band(noise(n), 600, 5200) * am
    ed = ed / (np.max(np.abs(ed)) + 1e-9)
    y = 0.75 * ar * raj + 0.4 * ed
    # emenda: os últimos X s se misturam no começo
    nL = int(L * SR)
    nX = n - nL
    fade = np.linspace(0, 1, nX)
    out = y[:nL].copy()
    out[:nX] = out[:nX] * fade + y[nL:] * (1 - fade)
    # sem o fade final do save (o laço tem de emendar): grava direto
    out = out - np.mean(out)
    out = out / (np.max(np.abs(out)) + 1e-9) * 0.8
    import wave, tempfile, subprocess
    pcm = (out * 32767).astype(np.int16)
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    dst = os.path.abspath(os.path.join(R.OUT, "asa_vento.ogg"))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4", dst], check=True)
    os.remove(tmp)
    print("asa_vento", L, "s ->", dst)

if __name__ == "__main__":
    asa_abre()
    asa_pouso()
    asa_vento()
