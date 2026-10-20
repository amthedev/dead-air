# Steam store and library capsules from the key art renders (dev/key_art.tscn) into dev/out/store; see docs/STEAM.md §4.
# uv run --with pillow python3 tools/store/capsules.py "$PWD"
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
ROOT = sys.argv[1]
OUT = ROOT + "/dev/out/store/"
FONT = ROOT + "/assets/fonts/BarlowCondensed-SemiBold.ttf"
INK = (218, 212, 196)

def art(name):
    return Image.open(OUT + name + ".png").convert("RGB")

def fit(im, w, h, ax=0.5, ay=0.5):
    """Scale to cover w×h, then crop around (ax, ay)."""
    s = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    x = round((im.width - w) * ax)
    y = round((im.height - h) * ay)
    return im.crop((x, y, x + w, y + h))

def shade(im, side="left", strength=0.75, reach=0.6):
    """Darken towards one side (or the top) so the logo reads."""
    w, h = im.size
    g = Image.new("L", (w, h))
    px = g.load()
    for i in range(w if side in ("left", "right") else h):
        f = i / ((w if side in ("left", "right") else h) * reach)
        a = int(255 * strength * max(0.0, 1.0 - f) ** 1.3)
        for j in range(h if side in ("left", "right") else w):
            if side == "left":
                px[i, j] = a
            elif side == "right":
                px[w - 1 - i, j] = a
            else:
                px[j, i] = a
    black = Image.new("RGB", (w, h), (4, 4, 5))
    return Image.composite(black, im, g)

LOGO_SRC = ROOT + "/assets/brand/logo.png"   # a logo oficial (DEAD AIR + a onda que vira flatline), fundo já transparente


def logo(text_h):
    """A logo oficial numa camada transparente, com uma sombra suave por baixo.
    `text_h` é a altura só das letras; a imagem (letras + onda) fica ~1,9x isso."""
    src = Image.open(LOGO_SRC).convert("RGBA")
    target_h = int(text_h * 1.9)
    s = target_h / src.height
    lg = src.resize((max(1, round(src.width * s)), target_h), Image.LANCZOS)
    pad = max(2, text_h // 10)
    layer = Image.new("RGBA", (lg.width + pad * 2, lg.height + pad * 2), (0, 0, 0, 0))
    shadow = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    sh = Image.new("RGBA", lg.size, (0, 0, 0, 0))
    sh.putalpha(lg.getchannel("A").point(lambda a: int(a * 0.8)))
    shadow.alpha_composite(sh, (pad + 3, pad + 4))
    shadow = shadow.filter(ImageFilter.GaussianBlur(max(2, text_h // 12)))
    layer.alpha_composite(shadow)
    layer.alpha_composite(lg, (pad, pad))
    return layer

def put(im, lg, x, y):
    base = im.convert("RGBA")
    base.alpha_composite(lg, (int(x), int(y)))
    return base.convert("RGB")

# Header capsule 920×430: the room, darkened on the left, the logo there.
im = shade(fit(art("art_header"), 920, 430), "left", 0.88, 0.5)
lg = logo(86)
im = put(im, lg, 22, 430 - lg.height - 40)
im.save(OUT + "header_capsule.png")
# Small capsule 462×174: mostly the logo.
im = shade(fit(art("art_small"), 462, 174), "left", 0.85, 0.85)
lg = logo(92)
im = put(im, lg, 14, (174 - lg.height) // 2)
im.save(OUT + "small_capsule.png")
# Main capsule 1232×706.
im = shade(fit(art("art_169"), 1232, 706, 0.55), "left", 0.8, 0.6)
lg = logo(150)
im = put(im, lg, 52, 70)
im.save(OUT + "main_capsule.png")
# Vertical capsule 748×896: the logo across the top.
im = shade(fit(art("art_vert"), 748, 896, 0.6, 0.65), "top", 0.85, 0.5)
lg = logo(150)
im = put(im, lg, (748 - lg.width) // 2, 34)
im.save(OUT + "vertical_capsule.png")
# Library capsule 600×900, from the vertical render shifted right (the doorway, the figure).
src = art("art_vert")
im = shade(fit(src.crop((240, 0, src.width, src.height)), 600, 900, 0.5, 0.6), "top", 0.85, 0.45)
lg = logo(128)
im = put(im, lg, (600 - lg.width) // 2, 40)
im.save(OUT + "library_capsule.png")
# Page background 1438×810: dim, no logo.
bg = fit(art("art_169"), 1438, 810)
Image.blend(Image.new("RGB", bg.size, (6, 6, 7)), bg, 0.45).save(OUT + "page_background.png")
# Library hero 3840×1240: no text.
fit(art("art_hero"), 3840, 1240).save(OUT + "library_hero.png")
# Library logo 1280×720, transparent.
lg = logo(400)
canvas = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
s = min(1220 / lg.width, 660 / lg.height)
lg = lg.resize((int(lg.width * s), int(lg.height * s)), Image.LANCZOS)
canvas.alpha_composite(lg, ((1280 - lg.width) // 2, (720 - lg.height) // 2))
canvas.save(OUT + "library_logo.png")
print("ok")
