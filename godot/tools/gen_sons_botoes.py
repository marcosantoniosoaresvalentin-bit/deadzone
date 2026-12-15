"""Sons dos botões do jogo (scripts/som_ui.gd), feitos do zero (síntese em código, nada gravado nem baixado).
Estilo do Deadzone: mecânico e metálico (peças de arma, travas, estojos), curtos e limpos para não cansar de
ouvir. O corpo de cada som fica entre 500 Hz e 6 kHz, que é o que o alto-falante do celular toca; o grave é só
um reforço para quem joga de fone.
  btn_toque      toque comum (a maioria dos botões): estalo duplo de uma chave seletora de metal
  btn_aba        trocar de aba ou seção: "toc" mais leve e mais grave, com um deslizar curtinho antes
  btn_abrir      abrir uma tela ou janela: sopro subindo e a trava de um estojo abrindo
  btn_fechar     fechar ou voltar: sopro descendo e a tampa encostando
  btn_confirmar  confirmar, equipar, pronto: dois estalos de metal (pente encaixando) e um bip curto de rádio
  btn_iniciar    INICIAR a partida: alavanca de manejo puxada e solta, o ferrolho batendo e o baque grave
  btn_comprar    compra feita: moedas caindo umas nas outras e o sino da caixa registradora
  btn_negado     não dá (falta dinheiro, mapa ou nível; equipe não está pronta): dois "tuns" abafados descendo
  btn_premio     coletar prêmio: arpejo de sininhos subindo com brilho
uso: python3 tools/gen_sons_botoes.py [pasta da prévia]  (precisa de numpy e do ffmpeg para gravar em .ogg)
     com a pasta, grava também prévia_botoes.ogg (todos em sequência) e prévia_botoes.txt (medidas)
"""
import os, sys, subprocess, tempfile, wave, math
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gen_sons_remedio as R
from gen_sons_remedio import SR, band

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "ui")
rng = np.random.default_rng(4096)
R.rng = rng


# ---------------- peças ----------------
def silencio(d):
    return np.zeros(int(d * SR))

def ponta(x, ms=20.0):
    """apaga devagar o fim (cortar uma ressonância ainda tocando dá estalo)"""
    n = min(len(x) // 4, int(ms * 0.001 * SR))
    if n > 1:
        x[-n:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n))
    return x

def put(y, x, at):
    """soma x em y a partir do instante at (s)"""
    i = int(round(at * SR))
    n = min(len(x), len(y) - i)
    if n > 0 and i >= 0:
        y[i:i + n] += x[:n]
    return y

def ruido(n):
    return rng.normal(0, 1, n)

def estalo(largura, lo, hi, amp):
    """estalo curtinho: rajada de ruído (largura em s) filtrada entre lo e hi"""
    n = max(8, int(largura * SR))
    x = np.zeros(n + 4096)
    x[:n] = ruido(n) * np.exp(-np.arange(n) / (n * 0.25))
    y = band(x, lo, hi)[: n + 600]
    return ponta(y / (np.max(np.abs(y)) + 1e-9) * amp, 8.0)

def ressoa(freqs, taus, amps, dur, jit=0.0):
    """ressonâncias amortecidas (metal, plástico, sino) começando no instante zero"""
    t = np.arange(int(dur * SR)) / SR
    y = np.zeros_like(t)
    for f, d, a in zip(freqs, taus, amps):
        f2 = f * (1 + rng.uniform(-jit, jit))
        y += a * np.sin(2 * np.pi * f2 * t + rng.uniform(0, 2 * np.pi)) * np.exp(-t / d)
    att = max(2, int(0.0003 * SR))
    y[:att] *= np.linspace(0, 1, att)
    return ponta(y)

def baque(f0, f1, tau, dur, amp, k=0.02):
    """baque: senoide que cai de tom (f0 -> f1 com constante k) e some em tau"""
    t = np.arange(int(dur * SR)) / SR
    f = f1 + (f0 - f1) * np.exp(-t / k)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return ponta(amp * np.sin(ph) * (1 - np.exp(-t / 0.0015)) * np.exp(-t / tau))

def biquad_bp(x, fc, q):
    """passa-faixa (biquad RBJ) com a frequência central podendo mudar a cada amostra"""
    n = len(x)
    fc = np.broadcast_to(np.asarray(fc, dtype=float), (n,))
    y = np.zeros(n)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(n):
        w0 = 2.0 * math.pi * min(fc[i], SR * 0.45) / SR
        al = math.sin(w0) / (2.0 * q)
        a0 = 1.0 + al
        b0 = al / a0
        a1 = -2.0 * math.cos(w0) / a0
        a2 = (1.0 - al) / a0
        yi = b0 * (x[i] - x2) - a1 * y1 - a2 * y2
        x2 = x1; x1 = x[i]; y2 = y1; y1 = yi
        y[i] = yi
    return y

def env_pico(n, pico=0.6, sobe=2.0, desce=1.6):
    """envelope que sobe até "pico" (fração da duração) e desce até zero no fim"""
    u = np.linspace(0, 1, n)
    e = np.where(u < pico, (u / pico) ** sobe, ((1 - u) / (1 - pico)) ** desce)
    return e

def sopro(dur, f0, f1, amp, q=1.4, pico=0.6):
    """ar passando (whoosh): ruído num filtro que anda de f0 até f1"""
    n = int(dur * SR)
    u = np.linspace(0, 1, n)
    fc = f0 * (f1 / f0) ** u
    x = biquad_bp(ruido(n), fc, q)
    x = x / (np.max(np.abs(x)) + 1e-9)
    return x * env_pico(n, pico) * amp

def bip(freqs, durs, amp, gap=0.004):
    """bipes de rádio em sequência (senoide com um pouco do 2º harmônico, sem estalar nas pontas)"""
    out = []
    for f, d in zip(freqs, durs):
        n = int(d * SR)
        t = np.arange(n) / SR
        w = np.sin(2 * np.pi * f * t) + 0.18 * np.sin(4 * np.pi * f * t)
        e = np.minimum(1.0, t / 0.003) * np.minimum(1.0, (d - t) / 0.012)
        out.append(w * np.clip(e, 0, 1))
        out.append(np.zeros(int(gap * SR)))
    return np.concatenate(out) * amp

def passa_baixa(x, fc):
    """passa-baixa pela FFT (borda suave)"""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1.0 / (1.0 + (f / fc) ** 4)
    return np.fft.irfft(X * g, len(x))

def sala(y, tam=0.2, mix=0.1, lo=150, hi=6000):
    """um pouco de sala (reflexões curtas e abafadas) para não soar seco; convolução pela FFT"""
    n = int(tam * SR)
    ir = ruido(n) * np.exp(-np.arange(n) / (n * 0.2))
    ir = band(np.concatenate([ir, np.zeros(2048)]), lo, hi)[:n]
    ir[: int(0.004 * SR)] = 0.0                       # a 1ª reflexão chega 4 ms depois
    L = 1 << int(np.ceil(np.log2(len(y) + n)))
    w = np.fft.irfft(np.fft.rfft(y, L) * np.fft.rfft(ir, L), L)[: len(y)]
    w = w / (np.max(np.abs(w)) + 1e-9) * np.max(np.abs(y))
    return y + w * mix


# ---------------- os sons ----------------
def btn_toque():
    y = silencio(0.10)
    # 1º contato da chave: estalo agudo e a lâmina de metal tinindo bem curto
    put(y, estalo(0.0006, 2500, 11000, 0.9), 0.0)
    put(y, ressoa([2380, 3710, 5240, 7300], [0.010, 0.0075, 0.005, 0.0035], [0.55, 0.32, 0.18, 0.08], 0.07, 0.01), 0.0)
    # a peça assentando (corpo, mais grave)
    put(y, baque(420, 260, 0.010, 0.05, 0.32, 0.006), 0.0)
    # 2º contato (a chave travando), 7 ms depois e mais fraco
    put(y, estalo(0.0004, 3000, 12000, 0.42), 0.007)
    put(y, ressoa([2650, 4100], [0.006, 0.004], [0.24, 0.11], 0.04, 0.01), 0.007)
    return sala(y, 0.08, 0.06, 800, 7000)

def btn_aba():
    y = silencio(0.11)
    put(y, sopro(0.026, 1800, 4200, 0.16, 1.2, 0.8), 0.0)        # a aba correndo
    at = 0.020
    put(y, estalo(0.0008, 900, 6000, 0.7), at)
    put(y, ressoa([1240, 2030, 3290], [0.014, 0.009, 0.005], [0.5, 0.24, 0.1], 0.08, 0.01), at)
    put(y, baque(330, 210, 0.014, 0.06, 0.3, 0.008), at)
    return sala(y, 0.08, 0.06, 600, 6000)

def btn_abrir():
    y = silencio(0.32)
    put(y, sopro(0.15, 450, 3300, 0.42, 1.3, 0.75), 0.0)          # sopro subindo
    at = 0.125
    # trava do estojo abrindo: dois estalos rápidos e a tampa soltando
    put(y, estalo(0.0007, 1500, 9000, 0.85), at)
    put(y, ressoa([1820, 2930, 4350], [0.016, 0.010, 0.006], [0.45, 0.25, 0.12], 0.09, 0.01), at)
    put(y, estalo(0.0005, 2500, 10000, 0.45), at + 0.016)
    put(y, ressoa([2100, 3350], [0.010, 0.006], [0.22, 0.10], 0.06, 0.01), at + 0.016)
    put(y, baque(380, 220, 0.035, 0.16, 0.42, 0.012), at)
    return sala(y, 0.18, 0.10)

def btn_fechar():
    y = silencio(0.26)
    put(y, sopro(0.11, 2900, 520, 0.36, 1.3, 0.35), 0.0)          # sopro descendo
    at = 0.088
    put(y, estalo(0.0009, 700, 6000, 0.7), at)
    put(y, ressoa([930, 1610, 2620], [0.020, 0.012, 0.007], [0.45, 0.22, 0.10], 0.10, 0.01), at)
    put(y, baque(320, 180, 0.035, 0.15, 0.42, 0.012), at)
    return sala(y, 0.16, 0.08)

def btn_confirmar():
    y = silencio(0.32)
    # "chk": o pente chegando (estalo leve e agudo)
    put(y, estalo(0.0006, 2200, 11000, 0.6), 0.0)
    put(y, ressoa([2900, 4400, 6100], [0.009, 0.006, 0.004], [0.35, 0.20, 0.10], 0.06, 0.01), 0.0)
    # "CHK": o pente encaixando (mais forte e com corpo)
    at = 0.052
    put(y, estalo(0.0009, 1200, 10000, 1.0), at)
    put(y, ressoa([1650, 2480, 3720, 5150], [0.022, 0.015, 0.010, 0.006], [0.55, 0.35, 0.20, 0.10], 0.11, 0.01), at)
    put(y, baque(300, 160, 0.03, 0.12, 0.5, 0.01), at)
    # bip curto de rádio (confirmado), baixinho por cima
    put(y, bip([1318.5, 1760.0], [0.035, 0.075], 0.13), at + 0.012)
    return sala(y, 0.15, 0.08)

def btn_iniciar():
    D = 1.3
    y = silencio(D)
    # 1) alavanca de manejo puxada: atrito de metal subindo até o fim do curso
    n = int(0.11 * SR)
    atr = band(np.concatenate([ruido(n), np.zeros(2048)]), 1500, 7000)[:n]
    atr = atr / (np.max(np.abs(atr)) + 1e-9)
    dentes = 1.0 + 0.6 * np.sin(2 * np.pi * np.cumsum(np.linspace(90, 260, n)) / SR)   # ranhuras passando
    atr *= np.linspace(0.12, 1.0, n) ** 1.4 * dentes * 0.32
    put(y, atr, 0.0)
    put(y, estalo(0.0008, 1800, 10000, 0.7), 0.11)                 # fim do curso
    put(y, ressoa([1450, 2620, 3940, 5600], [0.020, 0.014, 0.009, 0.006], [0.40, 0.25, 0.14, 0.07], 0.09, 0.01), 0.11)
    # 2) solta: o ferrolho corre para frente e bate (o estalo pesado de metal)
    at = 0.205
    put(y, sopro(0.035, 3200, 1400, 0.16, 1.0, 0.7), at - 0.035)
    put(y, estalo(0.0016, 600, 12000, 1.25), at)
    put(y, ressoa([880, 1690, 2470, 3580, 5230, 7400],
                  [0.090, 0.070, 0.050, 0.035, 0.022, 0.012],
                  [0.80, 0.60, 0.42, 0.26, 0.15, 0.07], 0.45, 0.01), at)
    put(y, ressoa([620, 1180, 1730], [0.30, 0.22, 0.16], [0.16, 0.12, 0.08], 0.9, 0.005), at)   # a caixa da arma ressoando
    put(y, baque(520, 240, 0.07, 0.3, 0.75, 0.01), at)              # o soco do metal (alto-falante do celular)
    put(y, baque(140, 60, 0.16, 0.6, 0.38, 0.03), at)               # e o grave (fone)
    # 3) o "vamos": subgrave longo e o ar em volta
    put(y, baque(75, 42, 0.40, 1.05, 0.32, 0.08), at + 0.004)
    rabo = sopro(0.9, 2400, 320, 0.26, 0.8, 0.08)
    put(y, rabo * np.exp(-np.arange(len(rabo)) / (0.3 * SR)), at + 0.01)
    y = sala(y, 0.40, 0.20, 120, 5000)
    return y

def btn_comprar():
    y = silencio(0.95)
    # moedas caindo umas nas outras (metal fino e inarmônico, cada uma um pouco diferente)
    tempos = [0.0, 0.048, 0.083, 0.128, 0.158]
    for k, at in enumerate(tempos):
        b = rng.uniform(0.94, 1.06)
        a = [1.0, 0.85, 0.75, 0.6, 0.45][k]
        put(y, estalo(0.0004, 3000, 12000, 0.5 * a), at)
        put(y, ressoa([2650 * b, 4210 * b, 6330 * b, 8170 * b], [0.16, 0.10, 0.06, 0.035],
                      [0.40 * a, 0.25 * a, 0.14 * a, 0.08 * a], 0.7, 0.01), at)
    # o sino da caixa registradora
    at = 0.205
    f = 1567.98
    put(y, estalo(0.0006, 2000, 9000, 0.35), at)
    put(y, ressoa([f, f * 2.01, f * 2.76, f * 5.40], [0.55, 0.25, 0.14, 0.06], [0.55, 0.12, 0.20, 0.06], 0.7), at)
    return sala(y, 0.30, 0.12)

def btn_negado():
    y = silencio(0.30)
    for at, f in [(0.0, 493.9), (0.115, 392.0)]:                   # si, sol (descendo)
        n = int(0.10 * SR)
        t = np.arange(n) / SR
        w = sum((1.0 / k) * np.sin(2 * np.pi * k * f * t) for k in range(1, 13))   # dente de serra
        w = passa_baixa(w, 2600)
        w = w + 0.8 * biquad_bp(w, 1250.0, 2.0)                    # nariz em 1,25 kHz (som de "não")
        w = w / (np.max(np.abs(w)) + 1e-9)
        e = (1 - np.exp(-t / 0.003)) * np.exp(-t / 0.034)
        put(y, ponta(w * e * 0.6), at)
        put(y, estalo(0.0009, 600, 4000, 0.3), at)
    return sala(y, 0.12, 0.06)

def btn_premio():
    y = silencio(1.15)
    put(y, sopro(0.26, 700, 5200, 0.09, 1.0, 0.85), 0.0)           # ar subindo por baixo
    notas = [1046.5, 1318.5, 1568.0, 2093.0]                      # dó, mi, sol, dó (subindo)
    for k, f in enumerate(notas):
        at = 0.062 * k
        a = 0.52 if k < 3 else 0.68
        put(y, ressoa([f, f * 2.0, f * 3.01, f * 4.17], [0.42, 0.18, 0.09, 0.05],
                      [a, a * 0.25, a * 0.12, a * 0.05], 0.85, 0.002), at)
        put(y, estalo(0.0003, 4000, 14000, 0.15), at)
    # brilho: tiquinhos agudos espalhados, cada vez mais raros
    for _ in range(42):
        at = 0.12 + 0.6 * rng.random() ** 1.6
        f = rng.uniform(5000, 11000)
        a = rng.uniform(0.02, 0.07) * max(0.0, 1 - (at - 0.12) / 0.65)
        put(y, ressoa([f], [rng.uniform(0.010, 0.030)], [a], 0.08), at)
    return sala(y, 0.40, 0.15)

SONS = [("btn_toque", btn_toque, 0.9), ("btn_aba", btn_aba, 0.9), ("btn_abrir", btn_abrir, 0.9),
        ("btn_fechar", btn_fechar, 0.9), ("btn_confirmar", btn_confirmar, 0.9), ("btn_iniciar", btn_iniciar, 0.92),
        ("btn_comprar", btn_comprar, 0.9), ("btn_negado", btn_negado, 0.9), ("btn_premio", btn_premio, 0.9)]


# ---------------- gravar e medir ----------------
def acabamento(y, peak):
    y = y - np.mean(y)
    fade = min(len(y), int(0.015 * SR))
    y[-fade:] *= np.linspace(1, 0, fade) ** 2
    return y / (np.max(np.abs(y)) + 1e-9) * peak

def grava(caminho, y):
    pcm = (np.clip(y, -1, 1) * 32767).astype(np.int16)
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", caminho], check=True)
    os.remove(tmp)

def medidas(y):
    """duração, pico, volume do trecho com som (dB), centro do espectro e quanto fica acima de 500 Hz"""
    a = np.abs(y)
    on = np.where(a > 0.01 * np.max(a))[0]
    seg = y[on[0]: on[-1] + 1] if len(on) else y
    rms = np.sqrt(np.mean(seg ** 2)) + 1e-12
    X = np.abs(np.fft.rfft(y)) ** 2
    f = np.fft.rfftfreq(len(y), 1 / SR)
    cen = float(np.sum(f * X) / (np.sum(X) + 1e-12))
    alto = float(np.sum(X[f >= 500]) / (np.sum(X) + 1e-12))
    Y = np.fft.rfft(seg)
    fs = np.fft.rfftfreq(len(seg), 1 / SR)
    cel = np.fft.irfft(Y * (1.0 / (1.0 + (500.0 / np.maximum(fs, 1.0)) ** 4)), len(seg))
    rcel = np.sqrt(np.mean(cel ** 2)) + 1e-12
    return {"s": len(y) / SR, "pico_db": 20 * np.log10(np.max(a) + 1e-12), "rms_db": 20 * np.log10(rms),
            "centro_hz": cen, "acima_500": alto, "cel_db": 20 * np.log10(rcel)}

if __name__ == "__main__":
    previa = sys.argv[1] if len(sys.argv) > 1 else ""
    junta = []
    linhas = []
    for nome, fn, pk in SONS:
        y = acabamento(fn(), pk)
        grava(os.path.abspath(os.path.join(OUT, nome + ".ogg")), y)
        m = medidas(y)
        linhas.append("%-14s %.2f s  pico %5.1f dB  volume %5.1f dB  no celular %5.1f dB  centro %5.0f Hz  acima de 500 Hz %3.0f%%" % (
            nome, m["s"], m["pico_db"], m["rms_db"], m["cel_db"], m["centro_hz"], 100 * m["acima_500"]))
        print(linhas[-1])
        junta += [y, silencio(0.6)]
    if previa:
        os.makedirs(previa, exist_ok=True)
        grava(os.path.join(previa, "previa_botoes.ogg"), np.concatenate(junta) * 0.9)
        with open(os.path.join(previa, "previa_botoes.txt"), "w", encoding="utf-8") as fh:
            fh.write("\n".join(linhas) + "\n")
