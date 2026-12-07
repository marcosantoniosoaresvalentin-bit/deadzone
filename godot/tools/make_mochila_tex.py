# Ferramenta (não vai no jogo): tecido da mochila (lona tipo cordura: trama fina e fibras), 256x256 sem emenda,
# cinza claro para multiplicar a cor de cada parte. Uso: python3 tools/make_mochila_tex.py assets/items/mochila_tecido.png
import numpy as np, sys, zlib, struct
N = 256
rng = np.random.default_rng(7)
y, x = np.mgrid[0:N, 0:N].astype(np.float32)
P = 32  # fios por repetição
wx = np.sin(x / N * 2 * np.pi * P)
wy = np.sin(y / N * 2 * np.pi * P)
over = (np.sign(np.sin(x / N * np.pi * P)) * np.sign(np.sin(y / N * np.pi * P))) > 0
weave = np.where(over, 0.5 + 0.5 * np.abs(wy) ** 0.6, 0.5 + 0.5 * np.abs(wx) ** 0.6)

def noise(scale, amp):
    f = np.fft.fftfreq(N)[:, None] ** 2 + np.fft.fftfreq(N)[None, :] ** 2
    s = np.exp(-f * (N / scale) ** 2)
    n = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * s))
    return (n - n.mean()) / (n.std() + 1e-6) * amp

fib = noise(80, 0.015) + noise(10, 0.025) + noise(2.5, 0.035)
v = np.clip(0.8 + 0.22 * (weave - 0.75) + fib, 0, 1)
img = (np.stack([v, v, v], -1) * 255).astype(np.uint8)
raw = b"".join(b"\0" + img[i].tobytes() for i in range(N))

def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)

open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0))
                              + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
