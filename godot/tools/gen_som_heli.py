"""Som da entrada "Helicóptero": o rotor é o do próprio jogo (assets/sfx/veiculos/heli.ogg, lido com a velocidade e o
tom mudando) e todo o resto é feito em código (síntese, nada gravado nem baixado).
Segue a linha do tempo do efeito (5,45 s):
  0,00  o helicóptero vem de longe, rápido (aparece na tela em 0,2): rotor baixinho, abafado e um pouco mais grave,
        que cresce, abre o brilho e sobe um pouco de tom (Doppler) enquanto se aproxima
  0,95  freia de nariz para cima: a pancada das pás fica cada vez mais grave e pesada (o máximo em 1,50)
  1,35  passa por cima (sai da tela) e chega: o ponto mais alto, com o sopro do rotor ("fuuu"); em 1,57 está parado
        em cima do lugar
  1,50  a corda é jogada: desenrola e cai (sopro rápido que sobe, tremulando)
  1,57  pairando logo acima: pancada das pás, assobio da turbina e a ventania do rotor no chão (ar e poeira)
  1,80  a corda bate no chão: baque grave + tapa
  1,85  o personagem desce escorregando pela corda: chiado das luvas no náilon, cada vez mais forte ("zzziiip")
  2,50  freia apertando a corda: chiado mais agudo, guinchando
  2,75  solta a corda (o chiado para de uma vez) e cai
  2,91  pousa com tudo, agachado num joelho e com a mão no chão: baque grave do corpo, estalo das botas no
        concreto, tilintar das fivelas e do mosquetão, a roupa chacoalhando e um sopro de poeira
  3,10  o helicóptero acelera (pancada mais forte e pesada, o tom sobe um pouco) e vai embora a partir de 3,50 (na
        tela de 3,6 até sair, em 5,1): o volume cai, o som vai abafando, o tom desce (Doppler), a ventania some
        rápido e fica um "uop-uop" longe, sumindo até ~5,3
  5,45  silêncio
O helicóptero abaixa uns 4 dB quando a corda bate no chão e no pouso, para não cobrir os detalhes.
uso: python3 tools/gen_som_heli.py  (precisa de numpy e do ffmpeg para ler o heli.ogg e gravar em .ogg)
"""
import os, sys, subprocess, tempfile, wave
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gen_sons_remedio as R
from gen_sons_remedio import SR, t_axis, band, modes, click, env_ad

AQUI = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(AQUI, "..", "assets", "sfx", "entradas")
HELI = os.path.join(AQUI, "..", "assets", "sfx", "veiculos", "heli.ogg")
rng = np.random.default_rng(574)
R.rng = rng

D = 5.45
T_APARECE = 0.2        # aparece na tela, ainda longe e rápido
T_NARIZ = 0.95         # começa a frear de nariz para cima (as pás vão ficando mais pesadas)
T_FLARE = 1.50         # a freada no ponto mais pesado, logo antes de parar
T_CHEGA = 1.57         # parado em cima do lugar
T_CORDA = 1.50         # a corda é jogada
T_CORDA_CHAO = 1.80    # a corda bate no chão
T_DESCE = 1.85         # começa a escorregar pela corda
T_FREIA = 2.50         # aperta a corda
T_SOLTA = 2.75         # solta a corda
T_POUSO = 2.91         # pousa
T_SOBE = 3.10          # o helicóptero acelera
T_VAI = 3.50           # vai embora
T_LONGE = 5.10         # sai da tela lá longe (o "uop-uop" ainda vai sumindo até ~5,3)

# o loop do jogo tem as pás mais lentas (~11 batidas/s) até ~1,25 s e mais rápidas (~14/s) de 1,3 s até a emenda
# (3,0 s), onde as batidas ficam irregulares por um instante. O leitor 1 lê a chegada e o pairar de uma vez só:
# começa onde precisar para terminar a troca logo antes da emenda (então a chegada de longe cai no trecho lento e
# o trecho rápido entra quando ele passa por cima); o leitor 2 assume no pouso, no começo do trecho rápido
FIM_L1 = 2.93          # onde o leitor 1 pode estar no loop no fim da troca (s)
P2_ALVO = 1.32         # mais ou menos onde o leitor 2 começa (s), no trecho rápido
T_TROCA = 2.915        # troca de leitor (escondida debaixo do pouso)


def save(name, y, peak=0.9):
    """grava o .ogg com o pico, lido de volta, em `peak`: o vorbis passa um pouco do pico do .wav (até uns 6 %, e
    não sobe certinho com o ganho), então ele tenta alguns ganhos e fica com o que chega mais perto"""
    y = y - np.mean(y)
    fade = min(len(y), int(0.03 * SR))
    y[-fade:] *= np.linspace(1, 0, fade)
    y = y / (np.max(np.abs(y)) + 1e-9)
    out = os.path.abspath(os.path.join(OUT, name + ".ogg"))
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name

    def grava(g):
        pcm = np.round(y * g * 32767).astype(np.int16)
        with wave.open(tmp, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", out],
                       check=True)
        lido = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", out, "-f", "f32le", "-"],
                              check=True, capture_output=True).stdout
        return float(np.max(np.abs(np.frombuffer(lido, np.float32))))

    melhor = None
    for g in peak / np.linspace(1.0, 1.07, 15):
        pico = grava(g)
        if melhor is None or abs(pico - peak) < abs(melhor[1] - peak):
            melhor = (g, pico)
        if abs(pico - peak) < 0.003:
            break
    if pico != melhor[1]:
        pico = grava(melhor[0])
    os.remove(tmp)
    print(name, round(len(y) / SR, 2), "s, pico", round(pico, 3), "->", out)


def janela(t, a, b, sa=0.01, sb=0.01):
    """1 entre a e b, com bordas suaves"""
    return np.clip((t - a) / sa, 0, 1) * np.clip((b - t) / sb, 0, 1)


def varre(t, f0, f1, a, b, curva=1.0):
    """frequência que vai de f0 a f1 entre a e b (exponencial)"""
    k = np.clip((t - a) / (b - a), 0, 1) ** curva
    return f0 * (f1 / f0) ** k


def fase(f):
    return 2 * np.pi * np.cumsum(f) / SR


def grave(t, at, f0, f1, tau, a):
    """baque grave: senoide que cai de f0 para f1 e some em tau"""
    y = np.zeros_like(t)
    m = t >= at
    tt = t[m] - at
    f = f1 + (f0 - f1) * np.exp(-tt / 0.07)
    y[m] = a * np.sin(fase(f)) * (1 - np.exp(-tt / 0.002)) * np.exp(-tt / tau)
    return y


def vento(ruido, fc, larg=0.32, lo=110, hi=9000, nb=16):
    """ruído passando por um filtro cujo centro (fc, um valor por amostra) anda"""
    out = np.zeros_like(ruido)
    lfc = np.log(np.maximum(fc, 1.0))
    for c in np.geomspace(lo, hi, nb):
        w = np.exp(-((np.log(c) - lfc) / larg) ** 2)
        out += band(ruido, c / 1.17, c * 1.17) * w
    return out


def db(v):
    return 10.0 ** (np.asarray(v) / 20.0)


def suave(v, seg):
    """média móvel centrada de "seg" segundos (arredonda os cantos de uma curva)"""
    m = max(1, int(seg * SR))
    vp = np.concatenate([np.full(m, v[0]), v, np.full(m, v[-1])])
    c = np.concatenate([[0.0], np.cumsum(vp)])
    a = np.arange(len(v)) + m - m // 2
    return (c[a + m] - c[a]) / m


def curva(t, pontos, seg=0.05):
    """valor que passa pelos pontos (tempo, valor), ligados por retas com os cantos arredondados"""
    ts, vs = zip(*pontos)
    return suave(np.interp(t, ts, vs), seg)


def morro(t, a, b, c, d):
    """0 antes de a, sobe até 1 em b, fica até c e desce até 0 em d (bordas em cosseno)"""
    s = 0.5 - 0.5 * np.cos(np.pi * np.clip((t - a) / (b - a), 0, 1))
    q = 0.5 + 0.5 * np.cos(np.pi * np.clip((t - c) / (d - c), 0, 1))
    return s * q


def ruido_lento(t, f):
    """curva aleatória suave entre -1 e 1, com umas f mudanças por segundo"""
    k = int(t[-1] * f) + 3
    pts = rng.uniform(-1, 1, k)
    p = t * f
    i = np.clip(p.astype(int), 0, k - 2)
    w = 0.5 - 0.5 * np.cos(np.pi * (p - i))
    return pts[i] * (1 - w) + pts[i + 1] * w


def passa_baixa(x, fc, ordem=2):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X / np.sqrt(1 + (f / fc) ** (2 * ordem)), len(x))


def passa_alta(x, fc, ordem=2):
    X = np.fft.rfft(x)
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1e-3)
    return np.fft.irfft(X / np.sqrt(1 + (fc / f) ** (2 * ordem)), len(x))


def abafa(x, fc):
    """passa-baixa que anda (fc = um valor por amostra): a distância abafando o som. Mistura versões filtradas
    sem atraso de fase (pela FFT), então a troca entre elas não dá eco nem chiado"""
    cs = np.geomspace(250.0, 16000.0, 10)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    pos = np.log(np.clip(fc, cs[0], cs[-1]) / cs[0]) / np.log(cs[-1] / cs[0]) * (len(cs) - 1)
    out = np.zeros_like(x)
    for k, c in enumerate(cs):
        w = np.clip(1 - np.abs(pos - k), 0, 1)
        if w.max() <= 0:
            continue
        v = x if k == len(cs) - 1 else np.fft.irfft(X / np.sqrt(1 + (f / c) ** 4), len(x))   # o último é aberto
        out += v * w
    return out


def convolve(a, b):
    n = len(a) + len(b) - 1
    nf = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(a, nf) * np.fft.rfft(b, nf), nf)[:n]


def trem(n, tempos, larg):
    """um morrinho (hanning de "larg" s) em cada instante: o ritmo das pás para modular outras camadas"""
    imp = np.zeros(n)
    for at in tempos:
        i = int(at * SR)
        if 0 <= i < n:
            imp[i] = 1.0
    return convolve(imp, np.hanning(max(3, int(larg * SR))))[int(larg * SR) // 2:][:n]


def satura(x, joelho):
    """amacia só os picos acima do joelho (o rotor fica mais cheio e pesado sem mexer no resto)"""
    if joelho <= 0:
        return x
    a = np.abs(x)
    k = 0.6 * joelho
    return np.sign(x) * np.where(a > joelho, joelho + k * np.tanh((a - joelho) / k), a)


def limita(y, teto, olhar=0.0025, solta=0.07):
    """limitador com antecipação: abaixa o volume só onde passa do teto, em rampa começando um pouquinho antes
    do pico (sem estalo), e volta devagar"""
    n = len(y)
    g = np.minimum(1.0, teto / np.maximum(np.abs(y), 1e-12))     # ganho que cada amostra precisa
    m = max(1, int(olhar * SR))
    h = g.copy()
    gp = np.concatenate([g, np.ones(m)])
    for k in range(1, m + 1):
        np.minimum(h, gp[k:k + n], out=h)                          # o menor ganho das próximas m amostras
    kr = np.exp(-1.0 / (solta * SR))
    hs = h.tolist()
    v = 1.0
    for i in range(n):                                             # volta devagar
        v = hs[i] if hs[i] < v else hs[i] + (v - hs[i]) * kr
        hs[i] = v
    c = np.concatenate([[0.0], np.cumsum(hs)])
    i = np.arange(n)
    lo = np.maximum(i - m + 1, 0)
    return y * (c[i + 1] - c[lo]) / (i + 1 - lo)                   # rampa que termina em cima do pico


# ---------------- o rotor (o loop do jogo) ----------------
def le_heli():
    """o loop do helicóptero do jogo, decodificado pelo ffmpeg"""
    p = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", HELI, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                       check=True, capture_output=True)
    return np.frombuffer(p.stdout, np.float32).astype(float)


def sobe_taxa(x, k=4):
    """o loop com k vezes mais amostras (pela FFT: como ele é periódico, a emenda continua perfeita)"""
    X = np.fft.rfft(x)
    Y = np.zeros(len(x) * k // 2 + 1, complex)
    Y[:len(X)] = X
    return np.fft.irfft(Y, len(x) * k) * k


def leitor(x4, pos, k=4):
    """lê o loop (com k vezes mais amostras) na posição pos, em segundos; passando do fim, dá a volta"""
    p = pos * SR * k
    i = np.floor(p).astype(np.int64)
    fr = p - i
    n4 = len(x4)
    return x4[i % n4] * (1 - fr) + x4[(i + 1) % n4] * fr


def marcas(x):
    """instantes (s) das pancadas das pás no loop: picos do envelope dos médios e agudos"""
    e = np.abs(band(x, 800, 6000))
    h = int(0.0025 * SR)
    e = convolve(np.concatenate([e, e[:3 * h]]), np.hanning(4 * h + 1))[2 * h:][:len(x)]   # dá a volta no fim
    e = e[::44]                                  # ~1 ms por ponto
    viz = 30
    ee = np.concatenate([e[-viz:], e, e[:viz]])
    lim = np.percentile(e, 60)
    mk = [i for i in range(len(e)) if e[i] >= lim and e[i] == ee[i:i + 2 * viz + 1].max()]
    return np.array(mk) * 44 / SR


def rotor(t):
    """o rotor: o loop do jogo lido com a velocidade (e o tom) mudando, reforçado por pancadas sintetizadas nas
    mesmas batidas das pás e pelo assobio da turbina. Devolve o som (ainda sem distância nem volume) e os instantes
    das pancadas"""
    n = len(t)
    x = le_heli()
    L = len(x) / SR
    x = passa_alta(x, 34)                    # o tremor abaixo do audível só gastaria volume
    mk = marcas(x)
    x4 = sobe_taxa(x)
    # velocidade de leitura = tom: de longe um pouco mais grave, sobe chegando (Doppler), assenta parado em cima,
    # sobe um pouco quando acelera e cai indo embora (Doppler)
    r = curva(t, [(0.0, 0.93), (T_APARECE, 0.935), (0.6, 0.96), (T_NARIZ, 1.0), (T_NARIZ + 0.2, 1.03),
                  (T_FLARE - 0.08, 1.008), (T_CHEGA + 0.05, 1.0), (T_SOBE, 1.0), (T_VAI, 1.055), (T_VAI + 0.25, 1.035),
                  (T_VAI + 0.65, 0.955), (T_VAI + 1.15, 0.895), (D, 0.865)], 0.08)
    # pairando: nunca parado
    r = r * (1 + 0.006 * ruido_lento(t, 1.1) * morro(t, T_CHEGA - 0.05, T_CHEGA + 0.15, T_SOBE - 0.15, T_SOBE + 0.05))
    lido = np.concatenate([[0.0], np.cumsum(r)[:-1]]) / SR
    p1 = FIM_L1 - lido[min(n - 1, int((T_TROCA + 0.05) * SR))] + lido
    # leitor 2: no meio da troca, os dois leitores estão no mesmo ponto entre duas pancadas
    ic = int(T_TROCA * SR)
    mu = np.concatenate([mk + k * L for k in range(-1, 4)])
    d1 = p1[ic] - mu[np.argmin(np.abs(mu - p1[ic]))]
    p2 = mu[np.argmin(np.abs(mu - P2_ALVO))] + d1 - lido[ic] + lido
    a = np.clip((t - (T_TROCA - 0.05)) / 0.1, 0, 1)
    y = leitor(x4, p1) * np.cos(a * np.pi / 2) + leitor(x4, p2) * np.sin(a * np.pi / 2)

    def nas_saidas(p):
        m = mu[(mu >= p[0]) & (mu <= p[-1])]
        return np.interp(m, p, t)
    t1, t2 = nas_saidas(p1), nas_saidas(p2)
    mt = np.sort(np.concatenate([t1[t1 < T_TROCA], t2[t2 >= T_TROCA]]))

    # reforço das pancadas: "uomp" grave (pesado na freada e quando acelera) + tapa do ar
    peso = curva(t, [(0.0, 0.25), (T_APARECE, 0.27), (T_NARIZ, 0.4), (T_NARIZ + 0.3, 0.8), (T_FLARE, 1.0),
                     (T_CHEGA + 0.1, 0.55), (T_CHEGA + 0.28, 0.4), (T_SOBE, 0.4), (T_SOBE + 0.2, 0.75), (T_VAI, 0.8),
                     (T_VAI + 0.35, 0.6), (D, 0.45)], 0.04)
    y += pancadas(t, mt, peso)
    # assobio da turbina: só perto (chegando, pairando e acelerando), sobe um pouco de tom quando acelera
    giro = curva(t, [(0, 1.0), (T_SOBE, 1.0), (T_VAI, 1.035), (D, 1.035)], 0.1)
    amp_t = curva(t, [(T_NARIZ + 0.2, 0.0), (T_FLARE, 0.8), (T_CHEGA + 0.18, 1.0), (T_SOBE, 1.0), (T_SOBE + 0.3, 1.3),
                      (T_VAI + 0.25, 0.6), (T_VAI + 0.65, 0.0)], 0.05)
    y += turbina(t, r * giro) * amp_t
    # amacia os picos das pancadas: o rotor fica mais cheio (e sobra espaço para o pouso)
    pair = (t > T_CHEGA + 0.15) & (t < T_SOBE - 0.25)
    y = satura(y, 2.0 * np.sqrt(np.mean(y[pair] ** 2)))
    return y, mt


def pancadas(t, mt, peso):
    """em cada batida das pás: um "uomp" grave (mais grave e mais longo quanto maior o peso) e um tapa do ar"""
    n = len(t)
    y = np.zeros(n)
    nk = int(0.16 * SR)
    tk = np.arange(nk) / SR
    tapa = band(rng.normal(0, 1, n + nk), 240, 1700)
    for at in mt:
        i0 = int(round((at - 0.006) * SR))
        if i0 < 0 or i0 >= n:
            continue
        m = min(nk, n - i0)
        pw = peso[i0]
        a = rng.uniform(0.8, 1.15)
        f = (52 + 50 * np.exp(-tk / 0.022)) * (1.06 - 0.12 * pw)       # mais pesado = mais grave
        uomp = np.sin(fase(f)) * (1 - np.exp(-tk / 0.003)) * np.exp(-tk / (0.032 + 0.03 * pw))
        tp = tapa[i0:i0 + nk] * (1 - np.exp(-tk / 0.0007)) * np.exp(-tk / 0.011)
        y[i0:i0 + m] += ((uomp * 0.34 * pw ** 1.3 + tp * 0.1 * (0.5 + pw)) * a)[:m]
    return y


def turbina(t, f_rel):
    """um tom agudo e um médio, cada um com uma "saia" estreita de ruído que treme: soa como turbina e nunca
    como uma nota parada"""
    n = len(t)
    y = np.zeros(n)
    for f0, a in [(3160.0, 0.0065), (1590.0, 0.0045)]:
        zr = passa_baixa(rng.normal(0, 1, n), 16.0)
        zi = passa_baixa(rng.normal(0, 1, n), 16.0)
        zr /= zr.std(); zi /= zi.std()
        ph = fase(f0 * f_rel * (1 + 0.002 * ruido_lento(t, 2.3))) + rng.uniform(0, 6.28)
        y += ((1 + 0.55 * zr) * np.cos(ph) + 0.55 * zi * np.sin(ph)) * a
    return y


# ---------------- vento do rotor ----------------
def ventania(t, mt):
    """a ventania do rotor batendo no chão (ar e poeira), o sopro de quando ele chega e o de quando vai embora"""
    n = len(t)
    pul = trem(n, mt, 0.05)                  # o ar vem em golpes, no ritmo das pás
    pul /= max(pul.max(), 1e-9)
    raj = ruido_lento(t, 1.6)
    raj2 = ruido_lento(t, 4.1)
    # ventania pairando: ruído largo, centro andando com as rajadas, golpes das pás por cima
    fc = 780 * np.exp(0.3 * raj + 0.14 * raj2) * curva(t, [(0, 1), (T_SOBE, 1), (T_SOBE + 0.35, 1.35),
                                                         (T_SOBE + 0.85, 0.8), (D, 0.8)])
    w = vento(rng.normal(0, 1, n), fc, 0.62, 120, 8000, 18)
    w *= (0.8 + 0.32 * pul) * (1 + 0.22 * raj)
    env = curva(t, [(T_CHEGA - 0.4, 0.0), (T_CHEGA - 0.23, 0.5), (T_CHEGA - 0.05, 1.0), (T_CHEGA + 0.13, 0.85),
                    (T_CHEGA + 0.25, 0.8), (T_SOLTA - 0.02, 0.8), (T_SOBE, 0.85), (T_SOBE + 0.2, 1.05),
                    (T_SOBE + 0.45, 0.95), (T_SOBE + 0.7, 0.36), (T_SOBE + 1.0, 0.06), (T_SOBE + 1.25, 0.0)], 0.05)
    y = w * env * 0.42
    # areia e poeira batendo: tiquinhos esparsos, mais nas rajadas
    grao = (rng.uniform(0, 1, n) < 0.006) * rng.normal(0, 1, n)
    y += band(grao, 2600, 8000) * env * (0.7 + 0.3 * raj) * 0.35
    # chegada: o sopro grande de quando ele passa por cima e freia
    ts = T_CHEGA - 0.12
    fc = 320 + 1000 * np.exp(-((t - ts) / 0.16) ** 2)
    s = vento(rng.normal(0, 1, n), fc, 0.42, 110, 7000, 16) * (0.72 + 0.38 * pul)
    y += s * morro(t, ts - 0.33, ts, ts + 0.02, ts + 0.42) ** 1.4 * 0.5
    # ida: sopro que desce de tom enquanto ele se afasta
    fc = varre(t, 1500, 330, T_VAI - 0.15, T_VAI + 0.6, 0.8)
    s = vento(rng.normal(0, 1, n), fc, 0.42, 110, 7000, 16) * (0.75 + 0.3 * pul)
    y += s * morro(t, T_VAI - 0.23, T_VAI + 0.02, T_VAI + 0.05, T_VAI + 0.65) ** 1.3 * 0.38
    return y


# ---------------- a corda ----------------
def corda(t):
    n = len(t)
    y = np.zeros(n)
    r1 = band(rng.normal(0, 1, n), 500, 3800)
    # desenrolando: a corda se soltando do rolo em batidinhas cada vez mais rápidas, roçando nela mesma
    at, k = T_CORDA, 0
    while at < T_CORDA + 0.18:
        y += r1 * env_ad(t, at, 0.0012, 0.008 + 0.004 * rng.uniform()) * rng.uniform(0.6, 1.0) * 0.26
        at += max(0.012, 0.03 - 0.0017 * k) * rng.uniform(0.8, 1.2)
        k += 1
    y += band(rng.normal(0, 1, n), 350, 2600) * morro(t, T_CORDA, T_CORDA + 0.05, T_CORDA + 0.11, T_CORDA + 0.21) * 0.08
    # caindo: sopro rápido que sobe de tom (ela ganha velocidade), tremulando no vento do rotor
    t0 = T_CORDA + 0.02
    fc = varre(t, 600, 3200, t0, T_CORDA_CHAO, 1.3)
    f_tr = varre(t, 9, 17, t0, T_CORDA_CHAO) * (1 + 0.15 * ruido_lento(t, 13))
    tr = 0.45 + 0.55 * np.abs(np.sin(fase(f_tr))) ** 1.5
    sobe = np.clip((t - t0) / (T_CORDA_CHAO - t0), 0, 1) ** 1.2
    y += vento(rng.normal(0, 1, n), fc, 0.3, 200, 9000, 14) * tr * sobe \
        * janela(t, t0, T_CORDA_CHAO, 0.04, 0.006) * 0.8
    # bate no chão: baque grave + tapa seco, e o resto da corda caindo por cima em tapas menores
    T = T_CORDA_CHAO
    r2 = rng.normal(0, 1, n)
    y += grave(t, T + 0.002, 140, 56, 0.075, 0.75)
    y += band(r2, 160, 1600) * env_ad(t, T, 0.0008, 0.036) * 1.25
    y += modes(D, T, [330, 560, 910], [0.03, 0.02, 0.012], [0.16, 0.1, 0.05])        # o "plaft" da corda grossa
    y += band(r2, 950, 7500) * env_ad(t, T, 0.0004, 0.010) * 0.9
    for dt, a in [(0.031, 0.42), (0.067, 0.28), (0.104, 0.17), (0.15, 0.09)]:
        y += band(r2, 160, 900) * env_ad(t, T + dt, 0.0008, 0.024) * 0.6 * a
        y += band(r2, 800, 6000) * env_ad(t, T + dt, 0.0005, 0.008) * 0.65 * a
        y += grave(t, T + dt, 120, 60, 0.05, 0.4 * a)
    y += passa_baixa(band(rng.normal(0, 1, n), 150, 3000), 1200) * env_ad(t, T + 0.01, 0.02, 0.16) * 0.1
    return y


# ---------------- a descida pela corda ----------------
def descida(t):
    n = len(t)
    # velocidade da descida (0 a 1) e o aperto da freada
    vel = curva(t, [(T_DESCE, 0.15), (T_DESCE + 0.12, 0.45), (T_DESCE + 0.4, 0.78), (T_FREIA, 1.0),
                    (T_FREIA + 0.15, 0.62), (T_SOLTA, 0.3)], 0.03)
    aperto = curva(t, [(T_FREIA - 0.02, 0.0), (T_FREIA + 0.06, 1.0), (T_SOLTA, 1.0)], 0.02)
    forte = curva(t, [(T_DESCE, 0.35), (T_DESCE + 0.2, 0.6), (T_DESCE + 0.5, 0.85), (T_FREIA, 1.0),
                      (T_FREIA + 0.05, 1.06), (T_SOLTA - 0.06, 0.98), (T_SOLTA, 0.9)], 0.02)
    corte = janela(t, T_DESCE, T_SOLTA, 0.035, 0.004)            # solta: para de uma vez (sem estalo)
    # chiado da luva no náilon: ruído claro, que sobe de brilho com a velocidade e mais ainda apertando
    fc = 1900 * (1 + 0.6 * vel) * (1 + 0.55 * aperto) * (1 + 0.08 * ruido_lento(t, 9))
    ch = vento(rng.normal(0, 1, n), fc, 0.5, 700, 7500, 14)
    # o trançado da corda passando pela luva: grãos num ritmo que acompanha a velocidade ("zzziii")
    fb = (300 + 480 * vel) * (1 + 0.03 * ruido_lento(t, 17))
    gr = 0.5 + 0.5 * np.cos(fase(fb))
    ch *= 0.55 + 0.9 * gr ** 3
    y = ch * forte * corte * 0.19
    # as botas apertando a corda por baixo: atrito mais grave e mais áspero
    bt = vento(rng.normal(0, 1, n), 650 * (1 + 0.4 * vel), 0.45, 200, 4000, 10)
    bt *= 0.6 + 0.4 * (rng.uniform(0, 1, n // 300 + 1) < 0.5).repeat(300)[:n]
    y += suave(bt, 0.0006) * forte * corte * 0.08
    # guincho da freada: o couro agarra e solta no náilon (tom que treme e oscila), sobe com o aperto
    fq = 2300 * (1 + 0.02 * ruido_lento(t, 23)) * (1 - 0.09 * np.clip((t - T_FREIA) / (T_SOLTA - T_FREIA), 0, 1))
    ph = fase(fq)
    gu = np.sin(ph) + 0.45 * np.sin(2 * ph + 0.7) + 0.2 * np.sin(3 * ph + 1.9)
    gu *= 0.5 + 0.5 * np.abs(ruido_lento(t, 31))
    y += band(gu, 1500, 8000) * aperto * corte * morro(t, T_FREIA, T_FREIA + 0.05, T_SOLTA - 0.06, T_SOLTA + 0.01) \
        * 0.07
    # a corda livre balançando quando ele solta, e o ar passando enquanto ele cai
    y += band(rng.normal(0, 1, n), 200, 1500) * env_ad(t, T_SOLTA + 0.004, 0.006, 0.05) * 0.07
    fc = varre(t, 350, 1600, T_SOLTA, T_POUSO, 1.2)
    y += vento(rng.normal(0, 1, n), fc, 0.4, 200, 6000, 12) * janela(t, T_SOLTA, T_POUSO, 0.08, 0.004) \
        * np.clip((t - T_SOLTA) / (T_POUSO - T_SOLTA), 0, 1) ** 2 * 0.14
    return y


# ---------------- o pouso ----------------
def pouso(t):
    n = len(t)
    T = T_POUSO
    y = np.zeros(n)
    # baque grave do corpo (40-90 Hz, chega um tiquinho depois do estalo das botas) e o "tum" que ainda aparece
    # em alto-falante pequeno
    y += grave(t, T + 0.004, 92, 41, 0.2, 1.1)
    y += grave(t, T + 0.002, 180, 85, 0.075, 0.95)
    # estalo das botas no concreto (as duas quase juntas), a joelheira batendo e a mão no chão logo depois
    rA, rB = rng.normal(0, 1, n), rng.normal(0, 1, n)
    for dt, a in [(0.0, 1.0), (0.012, 0.6)]:
        y += band(rA, 1500, 10000) * env_ad(t, T + dt, 0.0003, 0.008) * 0.62 * a
        y += band(rB, 150, 1800) * env_ad(t, T + dt, 0.0008, 0.045) * 1.25 * a
    y += click(D, T, 0.0008, 0.6, 2000, 11000)
    y += modes(D, T + 0.001, [240, 410, 690], [0.04, 0.03, 0.022], [0.25, 0.15, 0.08])   # o "toc" seco do impacto
    y += modes(D, T + 0.024, [620, 1130, 1870], [0.016, 0.01, 0.006], [0.13, 0.08, 0.04])    # joelheira: "toc"
    y += band(rB, 400, 3000) * env_ad(t, T + 0.024, 0.0005, 0.012) * 0.2
    y += band(rA, 700, 6000) * env_ad(t, T + 0.036, 0.0004, 0.009) * 0.38          # a mão
    y += grave(t, T + 0.036, 220, 120, 0.03, 0.18)
    # a sola raspando no concreto (o peso assentando)
    rasp = band(rng.normal(0, 1, n), 1800, 8000)
    rasp *= 0.4 + 0.6 * (rng.uniform(0, 1, n // 120 + 1) < 0.45).repeat(120)[:n]
    y += suave(rasp, 0.0002) * env_ad(t, T + 0.008, 0.005, 0.035) * 0.15
    # fivelas e mosquetão tilintando: 4 tiquinhos de metal em ~0,2 s
    for dt, a, fs in [(0.017, 0.17, [2380, 3970, 5650]), (0.074, 0.125, [3120, 4710, 6420]),
                      (0.138, 0.09, [2660, 4190, 6080]), (0.208, 0.066, [1940, 4580, 6930])]:
        fr = [f * rng.uniform(0.97, 1.03) for f in fs]
        y += modes(D, T + dt, fr, [0.035, 0.022, 0.013], [a, a * 0.6, a * 0.35])
        y += click(D, T + dt, 0.0005, a * 1.2, 3000, 12000)
    # a roupa chacoalhando (antes e depois do impacto)
    rp = band(rng.normal(0, 1, n), 450, 3800) * (0.5 + 0.5 * np.abs(ruido_lento(t, 45)))
    y += rp * (env_ad(t, T - 0.035, 0.015, 0.03) * 0.5 + env_ad(t, T + 0.004, 0.01, 0.09)) * 0.13
    # sopro de poeira
    y += passa_baixa(band(rng.normal(0, 1, n), 130, 3000), 1300) * env_ad(t, T + 0.012, 0.025, 0.22) * 0.14
    return y


def eco(y, mix=0.16):
    """o pátio devolvendo o som: algumas reflexões abafadas e uma cauda curta"""
    out = y.copy()
    for atraso, g, fc in [(0.021, 0.3, 3200), (0.037, 0.2, 2500), (0.061, 0.13, 1900), (0.089, 0.08, 1500)]:
        d = int(atraso * SR)
        out[d:] += passa_baixa(y, fc)[:-d] * g
    m = int(0.5 * SR)
    ir = rng.normal(0, 1, m) * np.exp(-np.arange(m) / (0.085 * SR))
    ir = band(ir, 180, 5000)
    ir[:int(0.012 * SR)] = 0
    w = convolve(y, ir)[:len(y)]
    return out + w / (np.max(np.abs(w)) + 1e-9) * np.max(np.abs(y)) * mix


def helicoptero():
    t = t_axis(D)
    rot, mt = rotor(t)
    # distância: abafado de longe, aberto em cima, fechando de novo quando vai embora
    fc = curva(t, [(0.0, 450), (T_APARECE, 500), (0.6, 780), (T_NARIZ, 1500), (T_NARIZ + 0.2, 3500),
                   (T_NARIZ + 0.35, 7500), (T_CHEGA - 0.15, 16000), (T_VAI, 16000), (T_VAI + 0.25, 8000),
                   (T_VAI + 0.55, 3400), (T_VAI + 0.9, 1800), (T_VAI + 1.25, 1100), (T_LONGE, 820), (D, 650)], 0.06)
    rot = abafa(rot, fc)
    # volume do rotor (dB, 0 = pairando)
    g = curva(t, [(0.0, -26), (T_APARECE, -23), (0.4, -19.5), (0.55, -17.0), (0.85, -11.5), (T_NARIZ + 0.1, -6.5),
                  (T_NARIZ + 0.3, -2.5), (T_CHEGA - 0.17, 0.0), (T_FLARE, 0.5), (T_CHEGA + 0.05, 0.3),
                  (T_CHEGA + 0.2, 0.0), (T_SOBE, 0.0), (T_SOBE + 0.25, 1.6), (T_VAI, 2.0), (T_VAI + 0.25, 1.0),
                  (T_VAI + 0.55, -3.0), (T_VAI + 0.9, -8.0), (T_VAI + 1.25, -13.0), (T_LONGE, -19.0),
                  (T_LONGE + 0.2, -24.0), (D, -34.0)], 0.05)
    g = g + 0.8 * ruido_lento(t, 1.3) * morro(t, T_CHEGA, T_CHEGA + 0.2, T_SOBE - 0.25, T_SOBE - 0.05)   # nunca parado
    ganho = db(g) * janela(t, 0.0, D, 0.12, 0.01)
    # abaixa o helicóptero na batida da corda e no pouso (e a ventania um pouco durante a descida)
    tc = T_CORDA_CHAO
    duck = 1 - (1 - db(-4.0)) * morro(t, tc - 0.02, tc - 0.002, tc + 0.05, tc + 0.23) \
        - (1 - db(-4.0)) * morro(t, T_POUSO - 0.022, T_POUSO - 0.002, T_POUSO + 0.08, T_POUSO + 0.25)
    heli = rot * ganho * duck \
        + ventania(t, mt) * duck * db(-2.0 * morro(t, T_DESCE, T_DESCE + 0.2, T_SOLTA - 0.07, T_SOLTA + 0.08))
    # o pouso passa por uma saturação macia: o pico vira corpo (e o grave ganha harmônicos que aparecem até em
    # alto-falante de celular)
    p = pouso(t)
    p = satura(p, 0.4 * np.max(np.abs(p)))
    efeitos = eco(corda(t) + descida(t) + p)
    y = heli + efeitos * db(-0.8)
    y = limita(y, np.max(np.abs(y)) * db(-2.5))                                # só raspa os picos mais altos
    y *= morro(t, -1, 0, D - 0.17, D - 0.01)                                   # some limpo no fim
    return y


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    save("helicoptero", helicoptero(), 0.9)
