"""Renders the project logo: a Real coin, in the Midnight theme's purple, dropping onto the ground.
Run from the repo root:  python scripts/make_logo.py
Writes media/logo.png (400x400, the CurseForge size) and media/logo@2x.png.
Pillow only. Drawn at 4x and downsampled for clean edges."""
import math
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

S = 1600
C = S // 2
GROUND = 1310
# Built around the Midnight theme accent (0.56, 0.40, 0.96) in RealReminder.lua.
MINT, EMERALD, DEEP, DARK = (214, 198, 255), (143, 102, 245), (84, 52, 172), (34, 20, 76)
CREAM = (247, 243, 255)
BG_EDGE, BG_CENTRE, SHADOW = (6, 4, 13), (32, 22, 60), (3, 2, 8)
FONT = r"C:\Windows\Fonts\palab.ttf"  # Palatino Linotype Bold


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def vgrad(size, top, bottom):
    ramp = Image.linear_gradient("L").resize((size, size))
    return Image.composite(Image.new("RGB", (size, size), bottom), Image.new("RGB", (size, size), top), ramp)


def layer():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def over(img, top, glow=0, times=1):
    """Composite a layer, optionally with a blurred copy underneath as a glow."""
    if glow:
        blurred = top.filter(ImageFilter.GaussianBlur(glow))
        for _ in range(times):
            img = Image.alpha_composite(img, blurred)
    return Image.alpha_composite(img, top)


def background():
    radial = Image.radial_gradient("L").resize((S, S), Image.BICUBIC)
    return Image.composite(Image.new("RGB", (S, S), BG_EDGE), Image.new("RGB", (S, S), BG_CENTRE), radial).convert("RGBA")


def coin(r):
    """A coin with a raised rim, beaded ring and embossed R, as an RGBA tile."""
    size = r * 2 + 8
    c = size // 2
    tile = Image.new("RGBA", (size, size), (0, 0, 0, 0))

    def disc(radius, fill):
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).ellipse((c - radius, c - radius, c + radius, c + radius), fill=255)
        tile.paste(fill, (0, 0), mask)

    disc(r, vgrad(size, MINT, DEEP))                                                 # rim
    disc(int(r * .86), vgrad(size, DEEP, lerp(EMERALD, MINT, .3)))                   # bevel: a step down
    disc(int(r * .82), vgrad(size, lerp(EMERALD, MINT, .25), lerp(DEEP, DARK, .25)))  # field

    d = ImageDraw.Draw(tile)
    ring = int(r * .68)
    d.ellipse((c - ring, c - ring, c + ring, c + ring), outline=DARK + (230,), width=max(3, r // 45))
    for i in range(28):
        a = 2 * math.pi * i / 28
        x, y, bead = c + math.cos(a) * r * .75, c + math.sin(a) * r * .75, max(2, r // 34)
        d.ellipse((x - bead, y - bead, x + bead, y + bead), fill=MINT + (235,))

    font = ImageFont.truetype(FONT, int(r * 1.12))
    box = d.textbbox((0, 0), "R", font=font)
    tx, ty = c - (box[0] + box[2]) / 2 + r * .02, c - (box[1] + box[3]) / 2
    emboss = max(3, r // 40)
    d.text((tx + emboss, ty + emboss), "R", font=font, fill=DARK + (255,))
    d.text((tx, ty), "R", font=font, fill=CREAM + (255,))

    # glossy sheen across the upper left
    sheen = Image.new("L", (size, size), 0)
    ImageDraw.Draw(sheen).polygon([(0, int(size * .42)), (int(size * .55), 0), (int(size * .82), 0), (0, int(size * .72))], fill=255)
    whole = Image.new("L", (size, size), 0)
    ImageDraw.Draw(whole).ellipse((c - r, c - r, c + r, c + r), fill=255)
    sheen = ImageChops.multiply(sheen.filter(ImageFilter.GaussianBlur(r * .09)), whole).point(lambda v: int(v * .16))
    tile.paste(Image.new("RGB", (size, size), (255, 255, 255)), (0, 0), sheen)

    ImageDraw.Draw(tile).ellipse((c - r, c - r, c + r, c + r), outline=DARK + (255,), width=max(4, r // 36))
    return tile


def place(img, tile, cx, cy):
    """Paste a tile centred on (cx, cy) with a coloured halo and a drop shadow."""
    x, y = int(cx - tile.width / 2), int(cy - tile.height / 2)
    alpha = tile.getchannel("A")
    for colour, strength, offset, blur in ((EMERALD, .55, (0, 0), 50), (SHADOW, .7, (10, 18), 16)):
        tint = Image.new("RGBA", tile.size, colour + (0,))
        tint.putalpha(alpha.point(lambda v, s=strength: int(v * s)))
        under = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        under.alpha_composite(tint, (x + offset[0], y + offset[1]))
        img = Image.alpha_composite(img, under.filter(ImageFilter.GaussianBlur(blur)))
    top = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    top.alpha_composite(tile, (x, y))
    return Image.alpha_composite(img, top)


img = background()

# ground line
ground, d = layer()
d.rounded_rectangle((250, GROUND + 26, S - 250, GROUND + 38), 6, fill=MINT + (140,))
img = over(img, ground)

# speed streaks above the coin, fading out towards the top
streaks, d = layer()
for dx, top, width, alpha in ((-230, 250, 34, 150), (0, 120, 46, 230), (230, 250, 34, 150), (-115, 400, 24, 110), (115, 400, 24, 110)):
    d.rounded_rectangle((C + dx - width / 2, top, C + dx + width / 2, 720), width / 2, fill=lerp(EMERALD, MINT, .35) + (alpha,))
fade = Image.linear_gradient("L").resize((S, S))
streaks.putalpha(ImageChops.multiply(streaks.getchannel("A"), fade.point(lambda v: min(255, int(v * 2.1)))))
img = over(img, streaks, 26, 2)

# ripples where it is about to land
ripples, d = layer()
for k in range(3):
    radius = 190 * (1 + k * .55)
    d.ellipse((C - radius, GROUND + 32 - radius * .16, C + radius, GROUND + 32 + radius * .16),
              outline=MINT + (int(200 * (1 - k * .45)),), width=10)
img = over(img, ripples, 10)

# shadow on the ground under the coin
shade, d = layer()
d.ellipse((C - 270, GROUND + 18, C + 270, GROUND + 18 + 81), fill=SHADOW + (180,))
img = Image.alpha_composite(img, shade.filter(ImageFilter.GaussianBlur(14)))

img = place(img, coin(350), C, GROUND - 470).convert("RGB")
img.resize((400, 400), Image.LANCZOS).save("media/logo.png")
img.resize((800, 800), Image.LANCZOS).save("media/logo@2x.png")
print("wrote media/logo.png and media/logo@2x.png")
