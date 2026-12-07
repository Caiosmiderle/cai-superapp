"""Logo do imacros com cabo de panela (pedido do Caio, 07/12/2026): o anel de progresso vira uma
panela vista de cima, com um cabo à direita, e não se confunde mais com o anel do Anilha.
Desenha em 4x e reduz. `desenhar(tamanho, fundo=True)` devolve a imagem RGBA.
Rodar da raiz:  python tools/logo_imacros.py  (gera o SVG e os PNGs do site em apps/macros/public/icons)
"""
import math

from PIL import Image, ImageDraw

VERDE = (0x0E, 0x7C, 0x5F)
# Geometria no quadro de 512 (a mesma do SVG).
CX, CY, R, TRACO = 190, 262, 112, 44
ANGULO_CABO = 10          # graus acima da horizontal, para a direita
CABO_INICIO = R
CABO_FIM = R + 140
PONTO = 28
ARCO = 0.72               # parte cheia do anel (o resto fica translúcido, como no logo antigo)


def _cabo():
    a = math.radians(ANGULO_CABO)
    return ((CX + CABO_INICIO * math.cos(a), CY - CABO_INICIO * math.sin(a)),
            (CX + CABO_FIM * math.cos(a), CY - CABO_FIM * math.sin(a)))


def desenhar(tamanho=512, fundo=True, raio_canto=112, margem=0.0):
    """margem: fração do quadro reservada em volta (ícone maskable)."""
    X = 4
    S = 512 * X
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if fundo:
        d.rounded_rectangle([0, 0, S - 1, S - 1], radius=raio_canto * X, fill=(*VERDE, 255))
    camada = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    c = ImageDraw.Draw(camada)
    esc = (1 - 2 * margem)
    off = 256 * (1 - esc)

    def p(x, y):
        return ((off + x * esc) * X, (off + y * esc) * X)

    def r(v):
        return v * esc * X

    # PIL desenha o traço para dentro da caixa: a caixa vai até a borda de fora do anel.
    caixa = [*p(CX - R - TRACO / 2, CY - R - TRACO / 2), *p(CX + R + TRACO / 2, CY + R + TRACO / 2)]
    tr = round(r(TRACO))
    c.ellipse(caixa, outline=(255, 255, 255, 72), width=tr)
    # Arco cheio: do topo, sentido horário. PIL mede o ângulo a partir da direita, horário.
    c.arc(caixa, start=-90, end=-90 + 360 * ARCO, fill=(255, 255, 255, 255), width=tr)
    for ang in (-90, -90 + 360 * ARCO):  # pontas arredondadas
        a = math.radians(ang)
        mx, my = CX + R * math.cos(a), CY + R * math.sin(a)
        x, y = p(mx, my)
        c.ellipse([x - tr / 2, y - tr / 2, x + tr / 2, y + tr / 2], fill=(255, 255, 255, 255))
    (x0, y0), (x1, y1) = _cabo()
    c.line([p(x0, y0), p(x1, y1)], fill=(255, 255, 255, 255), width=tr)
    for x, y in (p(x1, y1),):
        c.ellipse([x - tr / 2, y - tr / 2, x + tr / 2, y + tr / 2], fill=(255, 255, 255, 255))
    cx, cy = p(CX, CY)
    pr = r(PONTO)
    c.ellipse([cx - pr, cy - pr, cx + pr, cy + pr], fill=(255, 255, 255, 255))
    im.alpha_composite(camada)
    return im.resize((tamanho, tamanho), Image.LANCZOS)


def svg(margem=0.0, fundo_cheio=False):
    (x0, y0), (x1, y1) = _cabo()
    circ = 2 * math.pi * R
    esc = 1 - 2 * margem
    g = f'translate({256 * (1 - esc):.1f} {256 * (1 - esc):.1f}) scale({esc:.4f})' if margem else ''
    rx = '0' if fundo_cheio else '112'
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" rx="{rx}" fill="#0E7C5F"/>
  <g transform="{g}">
    <circle cx="{CX}" cy="{CY}" r="{R}" fill="none" stroke="#fff" stroke-opacity=".28" stroke-width="{TRACO}"/>
    <circle cx="{CX}" cy="{CY}" r="{R}" fill="none" stroke="#fff" stroke-width="{TRACO}" stroke-linecap="round"
      stroke-dasharray="{circ * ARCO:.2f} {circ:.2f}" transform="rotate(-90 {CX} {CY})"/>
    <line x1="{x0:.1f}" y1="{y0:.1f}" x2="{x1:.1f}" y2="{y1:.1f}" stroke="#fff" stroke-width="{TRACO}" stroke-linecap="round"/>
    <circle cx="{CX}" cy="{CY}" r="{PONTO}" fill="#fff"/>
  </g></svg>'''


if __name__ == "__main__":
    base = "apps/macros/public/icons"
    open(f"{base}/favicon.svg", "w", encoding="utf-8").write(svg())
    for n in (192, 512):
        desenhar(n).save(f"{base}/icon-{n}.png")
        # maskable: fundo cheio, desenho dentro da zona segura (80%).
        m = desenhar(n, raio_canto=0, margem=0.1)
        m.save(f"{base}/maskable-{n}.png")
    # apple-touch-icon: quadrado cheio (o iOS arredonda).
    desenhar(180, raio_canto=0).convert("RGB").save(f"{base}/apple-touch-icon.png")
    print("ok")
