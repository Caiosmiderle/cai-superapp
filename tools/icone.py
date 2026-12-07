"""Ícone do C.A.I. Superapp: três terços divididos por linhas que saem do centro (estilo estrela
de três pontas, pedido do Caio). CRUNNING em cima à esquerda, Anilha em cima à direita, imacros
embaixo; cada terço com o fundo e o logo do próprio app, tirados dos ícones dos submódulos.
Rodar da raiz do repo:  python tools/icone.py
"""
import math

from PIL import Image, ImageDraw

S = 1024
C = S / 2
X = 4  # desenha as divisórias em 4x e reduz (borda lisa)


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
        fundo = px[borda, y][canal] if px[borda, y][3] else px[w // 2, borda][canal]
        for x in range(w):
            r = px[x, y]
            if r[3] == 0:
                continue
            a = max(0.0, min(1.0, (r[canal] - fundo - folga) / max(1, alvo - fundo - folga)))
            if a > 0:
                po[x, y] = (*cor_logo[:3], int(a * 255))
    return out


def fundo(cor_cima, cor_baixo):
    f = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(f)
    for y in range(S):
        t = y / (S - 1)
        d.line([(0, y), (S, y)], fill=(*(int(cor_cima[i] + (cor_baixo[i] - cor_cima[i]) * t) for i in range(3)), 255))
    return f


def com_logo(base, logo, caixa, largura, centro):
    logo = logo.crop(caixa)
    esc = largura / logo.width
    logo = logo.resize((round(logo.width * esc), round(logo.height * esc)), Image.LANCZOS)
    base.alpha_composite(logo, (round(centro[0] - logo.width / 2), round(centro[1] - logo.height / 2)))
    return base


def ponta(graus, raio=S * 2):
    """Ponto longe do centro no ângulo dado (0° = direita, 90° = cima)."""
    r = math.radians(graus)
    return (C + raio * math.cos(r), C - raio * math.sin(r))


def setor(de, ate):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).polygon([(C, C), ponta(de), ponta((de + ate) / 2), ponta(ate)], fill=255)
    return m


crun = Image.open("apps/crunning/App/Recursos/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")
anil = Image.open("apps/anilha/public/icon-512.png")
macr = Image.open("apps/macros/public/icons/icon-512.png")

# Braços da estrela em 90° (cima), 210° (embaixo à esquerda) e 330° (embaixo à direita).
terco_crun = com_logo(fundo((0x26, 0x2E, 0x24), (0x0B, 0x0F, 0x0D)),
                      mascara(crun, 1, (0x8B, 0xE1, 0x05), folga=40), (205, 265, 840, 755), 300, (262, 345))
terco_anil = com_logo(fundo((0x5A, 0xC8, 0xFF), (0x00, 0x99, 0xFF)),
                      mascara(anil, 0, (255, 255, 255)), (95, 95, 417, 417), 270, (762, 345))
terco_macr = com_logo(fundo((0x0E, 0x7C, 0x5F), (0x0E, 0x7C, 0x5F)),
                      mascara(macr, 0, (255, 255, 255)), (40, 120, 480, 400), 390, (512, 785))

icone = Image.new("RGBA", (S, S))
icone.paste(terco_crun, (0, 0), setor(90, 210))
icone.paste(terco_anil, (0, 0), setor(-30, 90))
icone.paste(terco_macr, (0, 0), setor(210, 330))

# Divisórias: três linhas do centro até a borda.
linhas = Image.new("RGBA", (S * X, S * X), (0, 0, 0, 0))
d = ImageDraw.Draw(linhas)
for graus in (90, 210, 330):
    fim = ponta(graus, S)
    d.line([(C * X, C * X), (fim[0] * X, fim[1] * X)], fill=(255, 255, 255, 255), width=14 * X)
d.ellipse([(C - 7) * X, (C - 7) * X, (C + 7) * X, (C + 7) * X], fill=(255, 255, 255, 255))
icone.alpha_composite(linhas.resize((S, S), Image.LANCZOS))
icone.convert("RGB").save("Recursos/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")

# Logos pequenos do seletor: o ícone inteiro de cada app.
for nome, im in (("LogoCrunning", crun), ("LogoAnilha", anil), ("LogoImacros", macr)):
    im.convert("RGBA").resize((120, 120), Image.LANCZOS).save(f"Recursos/Assets.xcassets/{nome}.imageset/{nome}.png")
print("ok")
