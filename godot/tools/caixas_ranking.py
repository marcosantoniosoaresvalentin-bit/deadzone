# CAIXAS DO RANKING (prêmio do 1º ao 10º lugar): feitas aqui, a partir da caixa amarela do jogo
# (assets/ui/missoes/caixa_4.png). A pintura troca de cor (a sombra, o desgaste e os riscos ficam) e, no 1º, 2º e
# 3º lugar, o metal também muda (ouro, cromo e cobre). Saem em assets/ui/ranking/caixa_N.png (N = 1 a 10).
# Rodar da pasta godot/:  python3 -I tools/caixas_ranking.py
import os
import numpy as np
from PIL import Image

SRC = "assets/ui/missoes/caixa_4.png"
OUT = "assets/ui/ranking"

# cor da pintura (0..1) e o metal de cada colocação
CAIXAS = {
	1: ((0.075, 0.068, 0.072), "ouro"),      # Campeão: preta com metal de ouro
	2: ((0.64, 0.67, 0.72), "cromo"),        # Prata: prateada com cromo
	3: ((0.47, 0.24, 0.10), "cobre"),        # Bronze: bronze escuro com metal acobreado
	4: ((0.70, 0.06, 0.11), ""),             # Rubi
	5: ((0.09, 0.23, 0.74), ""),             # Safira
	6: ((0.46, 0.14, 0.70), ""),             # Ametista
	7: ((0.05, 0.52, 0.28), ""),             # Esmeralda
	8: ((0.88, 0.27, 0.60), ""),             # Quartzo rosa
	9: ((0.04, 0.58, 0.62), ""),             # Turquesa
	10: ((0.27, 0.28, 0.30), ""),            # Ônix
}


def smooth(a, b, x):
	t = np.clip((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


def main():
	im = np.asarray(Image.open(SRC).convert("RGBA")).astype(np.float64) / 255.0
	rgb = im[:, :, :3]
	alpha = im[:, :, 3]
	mx = rgb.max(axis=2)
	mn = rgb.min(axis=2)
	sat = (mx - mn) / (mx + 1e-6)
	# quanto o ponto é pintura (amarelo) e quanto é metal (cinza)
	w = smooth(0.16, 0.38, sat)[:, :, None]
	lum = (rgb * np.array([0.299, 0.587, 0.114])).sum(axis=2)
	ref = np.median(mx[(sat > 0.35) & (alpha > 0.8)])
	f = (mx / ref)[:, :, None]                       # sombra e brilho da pintura original
	os.makedirs(OUT, exist_ok=True)
	for n, (cor, metal) in CAIXAS.items():
		c = np.array(cor)
		escura = c.max() < 0.2
		tinta = c * f
		if escura:
			tinta = tinta * 1.5 + lum[:, :, None] * 0.06          # preta: ainda dá para ver os detalhes
		tinta = np.clip(tinta, 0.0, 1.0)
		L = lum[:, :, None]
		if metal == "ouro":
			met = np.clip(L * np.array([1.38, 1.08, 0.52]) + np.array([0.06, 0.035, 0.0]), 0.0, 1.0)
		elif metal == "cromo":
			k = np.clip((L - 0.45) * 1.3 + 0.6, 0.0, 1.0)
			met = np.clip(k * np.array([0.96, 0.99, 1.06]), 0.0, 1.0)
		elif metal == "cobre":
			met = np.clip(L * np.array([1.25, 0.86, 0.62]), 0.0, 1.0)
		else:
			met = rgb
		out = tinta * w + met * (1.0 - w)
		o = np.concatenate([out, alpha[:, :, None]], axis=2)
		Image.fromarray((np.clip(o, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGBA").save(
			os.path.join(OUT, "caixa_%d.png" % n), optimize=True)
		print("caixa_%d.png" % n)


if __name__ == "__main__":
	main()
