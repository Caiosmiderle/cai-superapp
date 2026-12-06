"""Ícone do C.A.I. Superapp: os três logos lado a lado, um terço cada (pedido do Caio).

Lê os ícones dos submódulos, tira o fundo de cada logo e redesenha sobre faixas com as
cores de cada app. Rodar da raiz do repo:  python tools/icone.py
"""
from PIL import Image, ImageDraw

S = 1024
W = S // 3  # largura de cada faixa (a do meio leva o pixel que sobra)


def mascara(im, canal, cor_logo, borda=20, folga=0):
    """Alfa do logo pela distância ao fundo no mesmo y (o fundo pode ter degradê).
    `folga` ignora a vinheta do fundo (o do CRUNNING clareia no centro)."""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    po = out.load()
    alvo = cor_logo[canal]
    for y in range(h):
        fundo = px[borda, y][canal]
        if px[borda, y][3] == 0:  # canto transparente (ícone arredondado): usa o centro da borda
            fundo = px[w // 2, borda][canal]
        for x in range(w):
            r = px[x, y]
            if r[3] == 0:
                continue
            a = (r[canal] - fundo - folga) / max(1, alvo - fundo - folga)
            a = max(0.0, min(1.0, a))
            if a > 0:
                po[x, y] = (*cor_logo[:3], int(a * 255))
    return out


def faixa(cor_cima, cor_baixo, largura):
    f = Image.new("RGBA", (largura, S))
    d = ImageDraw.Draw(f)
    for y in range(S):
        t = y / (S - 1)
        c = tuple(int(cor_cima[i] + (cor_baixo[i] - cor_cima[i]) * t) for i in range(3))
        d.line([(0, y), (largura, y)], fill=(*c, 255))
    return f


def logo_em(fundo, logo, caixa, largura_max):
    logo = logo.crop(caixa)
    esc = largura_max / logo.width
    logo = logo.resize((int(logo.width * esc), int(logo.height * esc)), Image.LANCZOS)
    x = (fundo.width - logo.width) // 2
    y = (S - logo.height) // 2
    fundo.alpha_composite(logo, (x, y))
    return fundo


crun = Image.open("apps/crunning/App/Recursos/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")
anil = Image.open("apps/anilha/public/icon-512.png")
macr = Image.open("apps/macros/public/icons/icon-512.png")

f1 = logo_em(faixa((0x26, 0x2E, 0x24), (0x0B, 0x0F, 0x0D), W),
             mascara(crun, 1, (0x8B, 0xE1, 0x05), folga=40), (205, 265, 840, 755), 270)
f2 = logo_em(faixa((0x5A, 0xC8, 0xFF), (0x00, 0x99, 0xFF), S - 2 * W),
             mascara(anil, 0, (255, 255, 255)), (95, 95, 417, 417), 230)
f3 = logo_em(faixa((0x0E, 0x7C, 0x5F), (0x0E, 0x7C, 0x5F), W),
             mascara(macr, 0, (255, 255, 255)), (70, 70, 442, 442), 240)

icone = Image.new("RGBA", (S, S))
icone.paste(f1, (0, 0))
icone.paste(f2, (W, 0))
icone.paste(f3, (S - W, 0))
icone.convert("RGB").save("Recursos/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")

# Logos pequenos do seletor: o ícone de cada app.
for nome, im in (("LogoCrunning", crun), ("LogoAnilha", anil), ("LogoImacros", macr)):
    im.convert("RGBA").resize((120, 120), Image.LANCZOS).save(f"Recursos/Assets.xcassets/{nome}.imageset/{nome}.png")
print("ok")
