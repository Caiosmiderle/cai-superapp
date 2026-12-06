"""Ícone do C.A.I. Superapp: os ícones originais dos três apps, um terço de cada (pedido do Caio).

Os três ficam do mesmo tamanho e alinhados; a faixa da esquerda vem do CRUNNING, a do meio do
Anilha e a da direita do imacros, sem redesenhar nada. Rodar da raiz do repo:  python tools/icone.py
"""
from PIL import Image

S = 1024
W = S // 3  # largura das faixas das pontas (a do meio leva o pixel que sobra)


def inteiro(caminho, fundo=None):
    im = Image.open(caminho).convert("RGBA").resize((S, S), Image.LANCZOS)
    if fundo:  # o ícone do imacros tem cantos transparentes: preenche com o verde dele
        base = Image.new("RGBA", (S, S), (*fundo, 255))
        base.alpha_composite(im)
        im = base
    return im


crun = inteiro("apps/crunning/App/Recursos/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")
anil = inteiro("apps/anilha/public/icon-512.png")
macr = inteiro("apps/macros/public/icons/icon-512.png", fundo=(0x0E, 0x7C, 0x5F))

icone = Image.new("RGBA", (S, S))
icone.paste(crun.crop((0, 0, W, S)), (0, 0))
icone.paste(anil.crop((W, 0, S - W, S)), (W, 0))
icone.paste(macr.crop((S - W, 0, S, S)), (S - W, 0))
icone.convert("RGB").save("Recursos/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")

# Logos pequenos do seletor: o ícone inteiro de cada app.
for nome, im in (("LogoCrunning", crun), ("LogoAnilha", anil), ("LogoImacros", macr)):
    im.resize((120, 120), Image.LANCZOS).save(f"Recursos/Assets.xcassets/{nome}.imageset/{nome}.png")
print("ok")
