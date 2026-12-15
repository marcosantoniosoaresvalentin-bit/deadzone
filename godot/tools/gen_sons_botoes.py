"""Sons dos botões do jogo (scripts/som_ui.gd), feitos a partir de gravações reais com licença CC0 (domínio público).

As gravações ficam em tools/fontes_sons (de onde vem cada uma e a licença: fontes_sons/LICENCAS.txt); nenhum som de
outro jogo. Aqui elas são recortadas, mudam de altura, são equalizadas, juntadas em camadas e ganham um pouco de
sala, no estilo dos jogos de tiro de celular: toques curtos, firmes e agradáveis, e alguns botões com som próprio.
  btn_toque      toque comum (a maioria dos botões): estalo de uma chave de plástico firme, mais grave e com corpo
  btn_aba        trocar de aba ou seção: clique curto e leve, dobrado (dedo e tecla)
  btn_abrir      abrir uma tela ou janela: tecido subindo e o estalo de uma chave
  btn_fechar     fechar ou voltar: estalo mais grave e o tecido descendo
  btn_config     engrenagem das Configurações: catraca de três dentes
  btn_confirmar  confirmar, equipar, pronto: o toque e uma trava de metal encaixando
  btn_iniciar    INICIAR a partida: alavanca de manejo de um fuzil de verdade puxada e solta, com peso e sala
  btn_comprar    compra feita: o clique e moedas na mão
  btn_negado     não dá (falta dinheiro, mapa ou nível; equipe não está pronta): duas batidas abafadas descendo
  btn_premio     coletar prêmio: brilho de moedas crescendo, a bolsa de couro caindo e as moedas
Cada som sai com pico de 0,89; no jogo o volume é fixo e o ganho de cada som fica em som_ui.gd.
uso: python3 tools/gen_sons_botoes.py [--saida PASTA] [--wav]
     --saida: onde gravar os .ogg (padrão: assets/sfx/ui); --wav: grava também um .wav de cada (para conferir).
     Precisa de numpy e do ffmpeg.
"""
import os, sys, math, argparse, subprocess, tempfile, wave
sys.dont_write_bytecode = True
import numpy as np

SR = 44100
AQUI = os.path.dirname(os.path.abspath(__file__))
SAIDA = os.path.normpath(os.path.join(AQUI, "..", "assets", "sfx", "ui"))
PASTA_FONTES = os.path.join(AQUI, "fontes_sons")

# nome: (arquivo em fontes_sons, início em s, duração em s)
FONTES = {
    "sw2": ("kenney_ui_switch2.wav", 0, 1), "sw9": ("kenney_ui_switch9.wav", 0, 1),
    "sw26": ("kenney_ui_switch26.wav", 0, 1), "sw28": ("kenney_ui_switch28.wav", 0, 1),
    "click3": ("kenney_ui_click3.wav", 0, 1), "click4": ("kenney_ui_click4.wav", 0, 1),
    "click5": ("kenney_ui_click5.wav", 0, 1),
    "cloth2": ("kenney_rpg_cloth2.ogg", 0, 1), "latch": ("kenney_rpg_metalLatch.ogg", 0, 1),
    "coins": ("kenney_rpg_handleCoins.ogg", 0, 1), "coins2": ("kenney_rpg_handleCoins2.ogg", 0, 1),
    "bag": ("kenney_rpg_dropLeather.ogg", 0, 1), "book2": ("kenney_rpg_bookPlace2.ogg", 0, 1),
    "ar_ch": ("freesound_263513_ar15.wav", 0.20, 0.55),   # alavanca de manejo do AR-15 puxada e solta
}


# ---------------- base ----------------
def db(v):
    return 10.0 ** (v / 20.0)

def vazio(d):
    return np.zeros(int(d * SR))

def put(y, x, at, ganho_db=0.0):
    """soma x em y a partir do instante at (s), com ganho em dB"""
    i = int(at * SR)
    n = min(len(x), len(y) - i)
    if n > 0:
        y[i:i + n] += x[:n] * db(ganho_db)
    return y

def conv(a, b):
    n = len(a) + len(b) - 1
    L = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(a, L) * np.fft.rfft(b, L), L)[:n]


# ---------------- filtros ----------------
def _iir(x, b0, b1, b2, a1, a2):
    y = np.empty(len(x))
    x1 = x2 = y1 = y2 = 0.0
    for i, xi in enumerate(x.tolist()):
        yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = xi; y2 = y1; y1 = yi
        y[i] = yi
    return y

def biquad(x, tipo, f, q=0.7071, ganho=0.0):
    """filtro biquad (receitas RBJ), causal: lp, hp, bp, pico"""
    w0 = 2.0 * math.pi * min(f, 0.45 * SR) / SR
    cw, sw = math.cos(w0), math.sin(w0)
    al = sw / (2.0 * q)
    A = 10.0 ** (ganho / 40.0)
    if tipo == "lp":
        b = ((1 - cw) / 2, 1 - cw, (1 - cw) / 2); a = (1 + al, -2 * cw, 1 - al)
    elif tipo == "hp":
        b = ((1 + cw) / 2, -(1 + cw), (1 + cw) / 2); a = (1 + al, -2 * cw, 1 - al)
    elif tipo == "bp":
        b = (al, 0.0, -al); a = (1 + al, -2 * cw, 1 - al)
    elif tipo == "pico":
        b = (1 + al * A, -2 * cw, 1 - al * A); a = (1 + al / A, -2 * cw, 1 - al / A)
    else:
        raise ValueError(tipo)
    return _iir(x, b[0] / a[0], b[1] / a[0], b[2] / a[0], a[1] / a[0], a[2] / a[0])

def eq(x, *passos):
    """vários biquads em série: eq(x, ("lp", 6000, 0.7071), ("pico", 1300, 0.9, 3.0))"""
    for p in passos:
        x = biquad(x, *p)
    return x

def faixa_fft(x, lo=None, hi=None, ordem=2):
    """passa-faixa pela FFT (Butterworth só no módulo); para ruído, onde a fase não importa"""
    X = np.fft.rfft(x)
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1e-3)
    g = np.ones_like(f)
    if lo:
        g /= np.sqrt(1 + (lo / f) ** (2 * ordem))
    if hi:
        g /= np.sqrt(1 + (f / hi) ** (2 * ordem))
    return np.fft.irfft(X * g, len(x))


# ---------------- sala ----------------
_IRS = {}

def ir_sala(rt, pre, lo, hi, semente):
    """resposta de uma sala (ruído que some em rt segundos; o agudo some antes do grave)"""
    chave = (rt, pre, lo, hi, semente)
    if chave in _IRS:
        return _IRS[chave]
    r = np.random.default_rng(semente)
    n = int(round((min(3.5, rt * 1.15) + pre) * SR))
    t = np.arange(n) / SR
    tt = np.maximum(t - pre, 0.0)
    ir = np.zeros(n)
    for a, b, k in [(None, 700, 1.15), (700, 4000, 1.0), (4000, None, 0.5)]:
        x = faixa_fft(r.standard_normal(n), a, b, 3)
        ir += x * np.exp(-6.91 * tt / (rt * k))
    i0 = int(pre * SR)
    ir[:i0] = 0.0
    m = int(0.006 * SR)
    ir[i0:i0 + m] *= np.linspace(0, 1, m) ** 2
    ir = faixa_fft(ir, lo, hi, 2)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-12
    _IRS[chave] = ir
    return ir

def sala(y, rt=0.25, wet=-18.0, pre=0.007, lo=250, hi=6500):
    """seco no meio + sala diferente em cada lado (estéreo); y pode ser mono ou estéreo"""
    st = y if y.ndim == 2 else np.stack([y, y], axis=1)
    irs = [ir_sala(rt, pre, lo, hi, 101), ir_sala(rt, pre, lo, hi, 202)]
    n = len(st) + len(irs[0]) - 1
    out = np.zeros((n, 2))
    for c in range(2):
        out[:len(st), c] += st[:, c]
        out[:, c] += db(wet) * conv(st[:, c], irs[c])
    return out


# ---------------- gravações ----------------
_cache = {}

def fonte(nome):
    """a gravação em mono (44,1 kHz), sem nível contínuo e com pico 1"""
    if nome in _cache:
        return _cache[nome].copy()
    arq, ini, dur = FONTES[nome]
    r = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(ini), "-t", str(dur), "-i",
                        os.path.join(PASTA_FONTES, arq), "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                       capture_output=True, check=True)
    x = np.frombuffer(r.stdout, dtype=np.float32).astype(float)
    x = x - np.mean(x)
    x /= np.max(np.abs(x)) + 1e-12
    _cache[nome] = x
    return x.copy()

def inicio(x, lim=0.05, antes=0.002):
    """corta o silêncio do começo (deixa 2 ms antes do ataque)"""
    i = np.where(np.abs(x) > lim * np.max(np.abs(x)))[0]
    a = max(0, (i[0] if len(i) else 0) - int(antes * SR))
    y = x[a:].copy()
    m = int(0.001 * SR)
    y[:m] *= np.linspace(0, 1, m)
    return y

def tom(x, fator):
    """muda a altura pelo fator (e a duração junto), sem serrilhado (reamostra na FFT)"""
    n = len(x)
    n2 = max(8, int(round(n / fator)))
    X = np.fft.rfft(x)
    k = n2 // 2 + 1
    Y = np.zeros(k, dtype=complex)
    m = min(k, len(X))
    Y[:m] = X[:m]
    return np.fft.irfft(Y, n2) * (n2 / n)

def aperta(x, t0, tau):
    """encurta a cauda: a partir de t0 cai com constante tau"""
    t = np.arange(len(x)) / SR
    e = np.where(t < t0, 1.0, np.exp(-(t - t0) / tau))
    return x * e

def corta(x, dur, fade=0.012):
    """fica só com os primeiros dur segundos, apagando o fim"""
    y = x[:int(dur * SR)].copy()
    m = min(len(y), int(fade * SR))
    y[-m:] *= np.cos(np.linspace(0, np.pi / 2, m)) ** 2
    return y

def portao(x, lim_db=-38.0, faixa_db=-30.0, sol=0.004):
    """expansor: abaixa o chiado entre os estalos"""
    e = np.abs(x)
    w = max(1, int(sol * SR))
    e = np.convolve(e, np.ones(w) / w, "same")
    pk = np.max(e) + 1e-12
    nivel = 20 * np.log10(e / pk + 1e-12)
    gan = np.clip((nivel - lim_db) / 12.0, -1, 0)  # 12 dB de joelho
    gl = db(faixa_db * -gan)
    # suaviza o ganho (abre rápido, fecha devagar)
    out = np.empty_like(gl); v = 1.0
    a_ab, a_fe = np.exp(-1 / (0.0005 * SR)), np.exp(-1 / (0.03 * SR))
    for i, gi in enumerate(gl.tolist()):
        a = a_ab if gi > v else a_fe
        v = a * v + (1 - a) * gi
        out[i] = v
    return x * out

def corpo(x, fator=0.5, lp=500, ganho_db=-8.0):
    """peso: a própria gravação mais grave, só o grave"""
    c = tom(x, fator)
    c = eq(c, ("lp", lp, 0.7071), ("lp", lp, 0.7071))
    return c * db(ganho_db)

def ar_tecido(dur, sobe=True):
    """ar de tecido de verdade (pano mexendo), só o meio, subindo ou descendo"""
    a = fonte("cloth2")
    a = inicio(a, 0.1)
    a = eq(a, ("hp", 900, 0.7071), ("lp", 6000, 0.7071))
    a = a[:int(dur * SR)]
    t = np.linspace(0, 1, len(a))
    env = (t ** 1.6) if sobe else ((1 - t) ** 1.8)
    a = a * env
    return a / (np.max(np.abs(a)) + 1e-12)


# ---------------- os sons (cada um devolve o som em estéreo e o corte de grave do acabamento) ----------------
def s_toque():
    x = inicio(fonte("sw2"))
    x = tom(x, 0.8)
    x = aperta(x, 0.004, 0.016)
    x = eq(x, ("lp", 6000, 0.7071), ("pico", 1300, 0.9, 3.0), ("pico", 4500, 1.2, -4.0))
    y = vazio(0.16); put(y, x, 0.0)
    put(y, corpo(x, 0.6, 700, -9), 0.0)
    return sala(y, rt=0.12, wet=-24, pre=0.004, lo=400, hi=6000), 300

def s_aba():
    x = inicio(fonte("click3"))
    x = aperta(x, 0.005, 0.028)
    x = eq(x, ("lp", 7000, 0.7071), ("pico", 1800, 0.9, 4.0))
    y = vazio(0.15); put(y, x, 0.0)
    put(y, x, 0.012, -9)                      # o mesmo estalo bem perto: dedo e tecla (fica mais cheio)
    put(y, corpo(x, 0.6, 800, -8), 0.0)
    return sala(y, rt=0.10, wet=-25, pre=0.003, lo=500, hi=7000), 400

def s_abrir():
    c = inicio(fonte("sw26"))
    c = tom(c, 0.9)
    c = aperta(c, 0.005, 0.03)
    c = eq(c, ("lp", 8000, 0.7071), ("pico", 1100, 0.9, 2.0), ("pico", 4500, 1.2, -3.0))
    y = vazio(0.30)
    put(y, ar_tecido(0.085, True), 0.0, -11)
    put(y, c, 0.075)
    put(y, corpo(c, 0.55, 600, -9), 0.075)
    return sala(y, rt=0.16, wet=-22, pre=0.006, lo=350, hi=6000), 250

def s_fechar():
    c = inicio(fonte("sw28"))
    c = tom(c, 0.78)
    c = aperta(c, 0.005, 0.025)
    c = eq(c, ("lp", 6500, 0.7071), ("pico", 900, 0.9, 2.0))
    y = vazio(0.25)
    put(y, c, 0.0)
    put(y, corpo(c, 0.55, 500, -9), 0.0)
    put(y, ar_tecido(0.09, False), 0.012, -14)
    return sala(y, rt=0.14, wet=-23, pre=0.005, lo=300, hi=5500), 220

def s_config():
    """engrenagem: catraca de 3 dentes (estalos reais curtinhos de interruptor)"""
    d = [inicio(fonte(n)) for n in ("click4", "click5", "click3")]
    d = [aperta(eq(tom(x, f), ("lp", 5000, 0.7071), ("pico", 1500, 0.9, 3.0)), 0.002, 0.012)
         for x, f in zip(d, (0.85, 0.9, 0.8))]
    y = vazio(0.22)
    put(y, d[0], 0.000, -3)
    put(y, d[1], 0.036, -5)
    put(y, d[2], 0.074, 0)
    put(y, corpo(d[2], 0.55, 600, -9), 0.074)
    return sala(y, rt=0.12, wet=-24, pre=0.004, lo=400, hi=6000), 350

def s_confirmar():
    p = inicio(fonte("sw9")); p = aperta(tom(p, 0.9), 0.003, 0.015)
    l = inicio(fonte("latch")); l = tom(l, 0.72); l = aperta(l, 0.006, 0.035)
    l = eq(l, ("lp", 6000, 0.7071), ("pico", 4500, 1.0, -4.0), ("pico", 1600, 0.9, 3.0))
    y = vazio(0.30)
    put(y, eq(p, ("lp", 7000, 0.7071)), 0.0, -6)
    put(y, l, 0.045)
    put(y, corpo(l, 0.5, 450, -8), 0.045)
    return sala(y, rt=0.18, wet=-21, pre=0.006, lo=300, hi=6000), 220

def s_iniciar():
    x = fonte("ar_ch")
    x = portao(x, -30, -45)
    x = inicio(x, 0.08)
    x = eq(x, ("hp", 150, 0.7071), ("lp", 9000, 0.7071), ("pico", 5000, 1.0, -2.5), ("pico", 1200, 0.8, 2.0))
    # acha o soltar (o estalo mais forte depois de 120 ms)
    e = np.abs(x)
    i0 = int(0.12 * SR)
    ir = i0 + int(np.argmax(e[i0:i0 + int(0.3 * SR)]))
    x = corta(x, ir / SR + 0.28, 0.08)
    y = vazio(1.0)
    put(y, x, 0.0)
    rel = x[max(0, ir - int(0.002 * SR)):]
    put(y, corpo(rel, 0.5, 300, -3), ir / SR)
    put(y, corpo(rel, 0.35, 160, -6), ir / SR)
    return sala(y, rt=0.45, wet=-18, pre=0.010, lo=200, hi=5000), 60

def s_comprar():
    c = inicio(fonte("coins2"), 0.1)
    c = corta(c, 0.26, 0.06)
    c = eq(c, ("hp", 600, 0.7071), ("lp", 8000, 0.7071), ("pico", 5000, 1.0, -3.0), ("pico", 2200, 0.9, 2.0))
    k = inicio(fonte("sw9")); k = aperta(tom(k, 0.85), 0.003, 0.015)
    y = vazio(0.45)
    put(y, eq(k, ("lp", 6000, 0.7071)), 0.0, -4)
    put(y, corpo(k, 0.55, 600, -10), 0.0)
    put(y, c, 0.035, -1)
    return sala(y, rt=0.20, wet=-21, pre=0.006, lo=400, hi=7000), 300

def s_negado():
    """duas batidas abafadas descendo (madeira de verdade): tuc-tuc"""
    b = fonte("book2")
    b = b[max(0, int(np.argmax(np.abs(b))) - int(0.003 * SR)):]   # só a batida forte
    b = inicio(b, 0.05, 0.0)
    b = tom(b, 0.85); b = aperta(b, 0.006, 0.03)
    b = eq(b, ("hp", 200, 0.7071), ("lp", 4500, 0.7071), ("pico", 1200, 0.8, 4.0))
    y = vazio(0.35)
    put(y, b, 0.0, -1)
    put(y, tom(b, 0.88), 0.11, 0)
    put(y, corpo(b, 0.6, 400, -8), 0.11)
    return sala(y, rt=0.14, wet=-24, pre=0.005, lo=250, hi=4500), 180

def s_premio():
    m = inicio(fonte("coins"), 0.1)
    m = eq(m, ("hp", 700, 0.7071), ("lp", 7500, 0.7071), ("pico", 2500, 0.9, 3.0))
    # brilho: o tilintar das moedas mais agudo e ao contrário, crescendo até a batida
    br = tom(corta(m, 0.30, 0.05), 1.45)
    br = br[::-1]
    t = np.linspace(0, 1, len(br)); br = br * t ** 2
    bag = inicio(fonte("bag"), 0.1); bag = eq(tom(bag, 0.85), ("lp", 1800, 0.7071)); bag = aperta(bag, 0.01, 0.06)
    y = vazio(1.0)
    i = len(br) / SR
    put(y, eq(br, ("lp", 7000, 0.7071)), 0.0, -10)
    put(y, bag, i, -3)
    put(y, corpo(bag, 0.6, 300, -8), i)
    put(y, corta(m, 0.55, 0.15), i + 0.01, -2)
    return sala(y, rt=0.30, wet=-19, pre=0.008, lo=400, hi=8000), 200

SONS = [("btn_toque", s_toque), ("btn_aba", s_aba), ("btn_abrir", s_abrir), ("btn_fechar", s_fechar),
        ("btn_config", s_config), ("btn_confirmar", s_confirmar), ("btn_iniciar", s_iniciar),
        ("btn_comprar", s_comprar), ("btn_negado", s_negado), ("btn_premio", s_premio)]

# quanto o limitador tira da ponta do estalo (dB); o resto usa -4
LIMITE = {"btn_iniciar": -3.0, "btn_premio": -5.0, "btn_aba": -7.0, "btn_toque": -6.0}


# ---------------- acabamento, gravar e medir ----------------
def limita(st, lim_db=-4.0, olhar=0.0015, solta=0.025):
    """limitador com antecipação: tira só a ponta do estalo (o pico) para o som ficar mais cheio no mesmo pico"""
    x = st if st.ndim == 2 else st[:, None]
    pk = np.max(np.abs(x)) + 1e-12
    T = pk * db(lim_db)
    a = np.max(np.abs(x), axis=1)
    g = np.minimum(1.0, T / np.maximum(a, 1e-12))
    L = max(1, int(olhar * SR))
    # mínimo dos próximos L (o ganho já desce antes do pico chegar)
    gp = np.concatenate([g, np.ones(L)])
    gm = np.min(np.lib.stride_tricks.sliding_window_view(gp, L + 1), axis=1)[:len(g)]
    out = np.empty_like(gm); v = 1.0
    ar = np.exp(-1 / (solta * SR)); aa = np.exp(-1 / (0.0003 * SR))
    for i, gi in enumerate(gm.tolist()):
        v = (aa * v + (1 - aa) * gi) if gi < v else (ar * v + (1 - ar) * gi)
        out[i] = min(v, gi) if gi < v else v
    y = x * out[:, None]
    return y if st.ndim == 2 else y[:, 0]

def acabamento(st, corte_grave, pico=0.89):
    """tira o grave que não serve (corte por som), amacia o 3 kHz do alto-falante do celular, corta o silêncio
    do fim, apaga a ponta e normaliza o pico"""
    out = np.zeros_like(st)
    for c in range(2):
        x = st[:, c] - np.mean(st[:, c])
        x = biquad(biquad(x, "hp", corte_grave, 0.7071), "pico", 3000, 1.0, -2.0)
        out[:, c] = x
    a = np.max(np.abs(out), axis=1)
    on = np.where(a > db(-66.0) * np.max(a))[0]
    fim = min(len(out), (on[-1] + 1 if len(on) else len(out)) + int(0.01 * SR))
    out = out[:fim]
    m = min(len(out) // 3, int(0.03 * SR))
    out[-m:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, m)))[:, None]
    return out / (np.max(np.abs(out)) + 1e-12) * pico

def grava_wav(caminho, st):
    pcm = (np.clip(st, -1, 1) * 32767).astype(np.int16)
    with wave.open(caminho, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())

def grava_ogg(caminho, st):
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    try:
        grava_wav(tmp, st)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-map_metadata", "-1", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "6", caminho], check=True)
    finally:
        os.remove(tmp)

def ouvido(st):
    """volume como se ouve no alto-falante do celular: tira abaixo de 400 Hz, curva A do ouvido e pega o trecho
    de 50 ms mais forte (dB)"""
    x = st.mean(axis=1) if st.ndim == 2 else st
    n = len(x) + SR
    X = np.fft.rfft(x, n)
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1e-3)
    f2 = f * f
    A = (12194 ** 2 * f2 ** 2) / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2))
    A /= A[np.argmin(np.abs(f - 1000))]
    hp = (f / 400) ** 2 / np.sqrt(1 + (f / 400) ** 4)
    y = np.fft.irfft(X * A * hp, n)[:len(x)]
    w = int(0.05 * SR)
    c = np.cumsum(np.concatenate([[0], y * y]))
    return 10 * np.log10(np.max((c[w:] - c[:-w]) / w) + 1e-12) if len(y) > w else 10 * np.log10(np.mean(y * y))

def medidas(st):
    m = st.mean(axis=1)
    X = np.abs(np.fft.rfft(m)) ** 2
    f = np.fft.rfftfreq(len(m), 1 / SR)
    cen = float(np.sum(f * X) / (np.sum(X) + 1e-12))
    return {"s": len(st) / SR, "ouvido": ouvido(st), "centro_hz": cen,
            "acima_4k": float(np.sum(X[f >= 4000]) / (np.sum(X) + 1e-12))}

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--saida", default=SAIDA)
    ap.add_argument("--wav", action="store_true")
    a = ap.parse_args()
    os.makedirs(a.saida, exist_ok=True)
    for nome, fn in SONS:
        st, corte = fn()
        st = acabamento(limita(st, LIMITE.get(nome, -4.0)), corte)
        grava_ogg(os.path.join(a.saida, nome + ".ogg"), st)
        if a.wav:
            grava_wav(os.path.join(a.saida, nome + ".wav"), st)
        m = medidas(st)
        print("%-14s %.2f s  ouvido %6.1f dB  centro %5.0f Hz  acima de 4 kHz %4.1f%%" % (
            nome, m["s"], m["ouvido"], m["centro_hz"], 100 * m["acima_4k"]))

if __name__ == "__main__":
    main()
