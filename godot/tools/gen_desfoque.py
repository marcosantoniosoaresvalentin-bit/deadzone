# Arte de fundo desfocada da tela de carregamento (scripts/start.gd: fica atrás dos cards de novidades e some
# junto com eles, mostrando a arte nítida). Rodar de novo sempre que assets/ui/load0.jpg mudar:
#   cd godot && python3 -B tools/gen_desfoque.py
from PIL import Image, ImageFilter

ENTRA = "assets/ui/load0.jpg"
SAI = "assets/ui/load0_desfoque.jpg"
LARG = 960          # pequena: desfocada não precisa de detalhe (e pesa pouco)

im = Image.open(ENTRA).convert("RGB")
im = im.resize((LARG, round(im.height * LARG / im.width)), Image.LANCZOS)
im = im.filter(ImageFilter.GaussianBlur(LARG / 90.0))
im.save(SAI, quality=86, optimize=True, progressive=False)
print(SAI, im.size)
