"""Renders media/logo.png (400x400). Run from the repo root: python scripts/make_logo.py
Pillow only. Drawn at 4x and downsampled for clean edges."""
import math
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

S = 1600
C = S // 2
HORDE, ALLIANCE, MIDNIGHT = (214, 48, 40), (52, 124, 240), (146, 104, 248)
GOLD_LIGHT, GOLD_MID, GOLD_DARK, GOLD_DEEP = (255, 226, 140), (232, 172, 66), (150, 92, 26), (92, 52, 12)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def circle(draw, cx, cy, r, **kw):
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), **kw)


def disc_mask(r, cx=C, cy=C):
    m = Image.new("L", (S, S), 0)
    circle(ImageDraw.Draw(m), cx, cy, r, fill=255)
    return m


def ring_mask(r_outer, r_inner):
    m = disc_mask(r_outer)
    circle(ImageDraw.Draw(m), C, C, r_inner, fill=0)
    return m


def conic(colour_at, steps=720):
    """Image whose colour depends only on the angle around the centre."""
    img = Image.new("RGB", (S, S))
    d = ImageDraw.Draw(img)
    box = (-S, -S, 2 * S, 2 * S)
    for i in range(steps):
        a0 = 360 * i / steps
        d.pieslice(box, a0 - 0.3, a0 + 360 / steps + 0.3, fill=colour_at(a0))
    return img


def lit_gold(angle, light_angle=225, strength=1.0):
    """Gold shaded as if lit from the top-left: bright facing the light, dark away."""
    t = (math.cos(math.radians(angle - light_angle)) + 1) / 2  # 1 = facing light
    t = 0.5 + (t - 0.5) * strength
    return lerp(GOLD_DARK, GOLD_MID, t / 0.55) if t < 0.55 else lerp(GOLD_MID, GOLD_LIGHT, (t - 0.55) / 0.45)


# --- background: deep violet centre fading to near-black -------------------------
radial = Image.radial_gradient("L").resize((S, S), Image.BICUBIC)  # black centre, white edge
img = Image.composite(Image.new("RGB", (S, S), (9, 8, 15)), Image.new("RGB", (S, S), (40, 30, 66)), radial)

# --- tri-colour halo: Horde red, Alliance blue, Midnight violet ---------------------
def halo_colour(angle):
    stops = [(0, ALLIANCE), (120, MIDNIGHT), (240, HORDE), (360, ALLIANCE)]
    for (a0, c0), (a1, c1) in zip(stops, stops[1:]):
        if a0 <= angle <= a1:
            return lerp(c0, c1, (angle - a0) / (a1 - a0))
    return ALLIANCE

halo = conic(halo_colour)
black = Image.new("RGB", (S, S), 0)
R_HALO = int(S * 0.415)
glow = Image.composite(halo, black, ring_mask(R_HALO + 34, R_HALO - 34)).filter(ImageFilter.GaussianBlur(60))
line = Image.composite(halo, black, ring_mask(R_HALO + 9, R_HALO - 9)).filter(ImageFilter.GaussianBlur(3))
img = ImageChops.screen(img, glow)
img = ImageChops.screen(img, glow)
img = ImageChops.screen(img, line)

# --- coin -------------------------------------------------------------------------
R_COIN = int(S * 0.335)
R_FIELD = int(R_COIN * 0.84)

# soft shadow so the coin sits above the background
shadow = Image.new("L", (S, S), 0)
circle(ImageDraw.Draw(shadow), C + 14, C + 26, R_COIN + 6, fill=200)
shadow = shadow.filter(ImageFilter.GaussianBlur(36))
img = Image.composite(Image.new("RGB", (S, S), (4, 3, 8)), img, shadow)

# raised rim, lit from the top-left
rim = conic(lambda a: lit_gold(a, strength=1.25))
d = ImageDraw.Draw(rim, "RGBA")
for i in range(120):  # reeded edge
    a = math.radians(i * 3)
    x0, y0 = C + math.cos(a) * (R_COIN - 30), C + math.sin(a) * (R_COIN - 30)
    x1, y1 = C + math.cos(a) * (R_COIN + 2), C + math.sin(a) * (R_COIN + 2)
    d.line((x0, y0, x1, y1), fill=(70, 38, 6, 110), width=7)
img.paste(rim, (0, 0), disc_mask(R_COIN))

# bevel between rim and field: lit from the opposite side so it reads as a step down
bevel = conic(lambda a: lit_gold(a, light_angle=45, strength=1.3))
img.paste(bevel, (0, 0), disc_mask(R_FIELD + 16))

# the field: a diagonal light-to-dark wash
wash = Image.linear_gradient("L").resize((S, S)).rotate(38, resample=Image.BICUBIC)
field = Image.composite(Image.new("RGB", (S, S), lerp(GOLD_MID, GOLD_DARK, 0.8)),
                        Image.new("RGB", (S, S), lerp(GOLD_LIGHT, GOLD_MID, 0.85)), wash)
img.paste(field, (0, 0), disc_mask(R_FIELD))

d = ImageDraw.Draw(img, "RGBA")

# engraved inner ring with a ring of beads
R_RING = int(R_FIELD * 0.86)
circle(d, C + 3, C + 3, R_RING, outline=(255, 236, 170, 150), width=7)
circle(d, C, C, R_RING, outline=GOLD_DEEP + (220,), width=7)
R_BEADS = (R_FIELD + R_RING) // 2
for i in range(36):
    a = math.radians(i * 10)
    bx, by = C + math.cos(a) * R_BEADS, C + math.sin(a) * R_BEADS
    circle(d, bx + 3, by + 4, 12, fill=GOLD_DEEP + (200,))
    circle(d, bx, by, 12, fill=lerp(GOLD_MID, GOLD_LIGHT, 0.4) + (255,))
    circle(d, bx - 4, by - 4, 4, fill=(255, 248, 215, 230))

# embossed R
font = ImageFont.truetype(r"C:\Windows\Fonts\palab.ttf", int(R_RING * 1.62))
glyph = Image.new("L", (S, S), 0)
gd = ImageDraw.Draw(glyph)
box = gd.textbbox((0, 0), "R", font=font)
gd.text((C - (box[0] + box[2]) / 2 + 6, C - (box[1] + box[3]) / 2), "R", font=font, fill=255)

def shifted(mask, dx, dy, blur=0):
    out = ImageChops.offset(mask, dx, dy)
    return out.filter(ImageFilter.GaussianBlur(blur)) if blur else out

def tint(colour, mask, opacity):
    global img
    img = Image.composite(Image.new("RGB", (S, S), colour), img, mask.point(lambda v: int(v * opacity)))

tint((48, 22, 2), shifted(glyph, 16, 18, 8), 0.95)     # cast shadow, down-right
tint((255, 250, 220), shifted(glyph, -8, -9, 2), 1.0)  # lit edge, up-left
face = Image.composite(Image.new("RGB", (S, S), GOLD_MID), Image.new("RGB", (S, S), (255, 240, 180)),
                       Image.linear_gradient("L").resize((S, S)))
img.paste(face, (0, 0), glyph)

# glossy sheen across the upper-left of the coin
sheen = Image.new("L", (S, S), 0)
ImageDraw.Draw(sheen).polygon([(C - R_COIN, C - 90), (C + 80, C - R_COIN - 40), (C + 330, C - R_COIN - 40),
                               (C - R_COIN, C + 210)], fill=255)
sheen = ImageChops.multiply(sheen.filter(ImageFilter.GaussianBlur(50)), disc_mask(R_COIN))
tint((255, 255, 255), sheen, 0.17)

# crisp dark edge around the coin
d = ImageDraw.Draw(img, "RGBA")
circle(d, C, C, R_COIN, outline=(58, 30, 6, 255), width=8)

# --- reminder badge -----------------------------------------------------------------
BX, BY, BR = C + int(R_COIN * 0.72), C - int(R_COIN * 0.72), int(S * 0.105)
badge_shadow = Image.new("L", (S, S), 0)
circle(ImageDraw.Draw(badge_shadow), BX + 8, BY + 14, BR + 22, fill=170)
img = Image.composite(Image.new("RGB", (S, S), (4, 3, 8)), img, badge_shadow.filter(ImageFilter.GaussianBlur(20)))

d = ImageDraw.Draw(img, "RGBA")
circle(d, BX, BY, BR + 20, fill=(14, 11, 24, 255))  # dark gap separating badge from coin
grad = Image.linear_gradient("L").resize((BR * 2, BR * 2))
badge_fill = Image.composite(Image.new("RGB", (BR * 2, BR * 2), (170, 22, 26)),
                             Image.new("RGB", (BR * 2, BR * 2), (255, 96, 72)), grad)
badge_mask = Image.new("L", (BR * 2, BR * 2), 0)
ImageDraw.Draw(badge_mask).ellipse((0, 0, BR * 2 - 1, BR * 2 - 1), fill=255)
img.paste(badge_fill, (BX - BR, BY - BR), badge_mask)

d = ImageDraw.Draw(img, "RGBA")
d.arc((BX - BR + 10, BY - BR + 10, BX + BR - 10, BY + BR - 10), 190, 300, fill=(255, 190, 170, 150), width=8)
bang = ImageFont.truetype(r"C:\Windows\Fonts\seguibl.ttf", int(BR * 1.5))
bb = d.textbbox((0, 0), "!", font=bang)
d.text((BX - (bb[0] + bb[2]) / 2, BY - (bb[1] + bb[3]) / 2), "!", font=bang, fill=(255, 255, 255, 255))

img.resize((400, 400), Image.LANCZOS).save("media/logo.png")
img.resize((800, 800), Image.LANCZOS).save("media/logo@2x.png")
print("wrote media/logo.png")
