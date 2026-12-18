"""Builds the addon's image files in addon/ForeverLegacyPlanner/Media.
Run: python3 tools/make-media.py   (needs Pillow)"""
import os
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "addon", "ForeverLegacyPlanner", "Media")
os.makedirs(OUT, exist_ok=True)
def save(im, name):
    im.save(os.path.join(OUT, name), format="TGA", compression=None)  # uncompressed 32-bit TGA, which the game reads

# Banner: the web app's banner on a power-of-two canvas. The addon crops it with texture coordinates
# (BANNER_W x BANNER_H of the canvas holds the picture). Opacity .9 like the website.
src = Image.open(os.path.join(HERE, "banner-source.webp")).convert("RGB")
W = 1024; H = round(src.height * W / src.width)
pic = src.resize((W, H), Image.LANCZOS).convert("RGBA")
canvas = Image.new("RGBA", (1024, 512), (0, 0, 0, 0)); canvas.paste(pic, (0, 0))
save(canvas, "Banner.tga"); print("banner picture", W, H)

# Fade: a vertical alpha ramp (opaque at the bottom). Tinted with the page colour and laid over the
# banner, it reproduces the website's mask (solid to 50%, gone by 98%).
fade = Image.new("RGBA", (8, 256))
for y in range(256):
    t = y / 255
    a = 0 if t <= .5 else min(1, (t - .5) / .48)
    for x in range(8): fade.putpixel((x, y), (255, 255, 255, round(a * 255)))
save(fade, "Fade.tga")

# Rounded box for nine-slicing: white, 64x64, drawn at 4x and shrunk for smooth corners.
def rounded(r, name, border=False):
    S = 4; big = Image.new("RGBA", (64 * S, 64 * S), (255, 255, 255, 0)); d = ImageDraw.Draw(big)
    if border:  # a one-pixel outline only
        d.rounded_rectangle((0, 0, 64 * S - 1, 64 * S - 1), radius=r * S, outline=(255, 255, 255, 255), width=S)
    else:
        d.rounded_rectangle((0, 0, 64 * S - 1, 64 * S - 1), radius=r * S, fill=(255, 255, 255, 255))
    save(big.resize((64, 64), Image.LANCZOS), name)
for r in (6, 8, 12, 16):
    rounded(r, "Round%d.tga" % r); rounded(r, "Edge%d.tga" % r, border=True)

# Circle (dots, pills' ends, minimap button)
S = 4; big = Image.new("RGBA", (64 * S, 64 * S), (255, 255, 255, 0))
ImageDraw.Draw(big).ellipse((0, 0, 64 * S - 1, 64 * S - 1), fill=(255, 255, 255, 255))
save(big.resize((64, 64), Image.LANCZOS), "Circle.tga")
print("done")

# Small icons, white on transparent, tinted in game: chevron (down), check, close (x), gear, resize grip, grip (six dots)
def icon(name, draw):
    S = 8; big = Image.new("RGBA", (32 * S, 32 * S), (255, 255, 255, 0)); d = ImageDraw.Draw(big)
    draw(d, S); save(big.resize((32, 32), Image.LANCZOS), name)
W8 = (255, 255, 255, 255)
icon("Chevron.tga", lambda d, S: d.line([(8*S, 12*S), (16*S, 20*S), (24*S, 12*S)], fill=W8, width=3*S, joint="curve"))
icon("Check.tga", lambda d, S: d.line([(7*S, 16*S), (13*S, 22*S), (25*S, 9*S)], fill=W8, width=4*S, joint="curve"))
def _x(d, S):
    d.line([(9*S, 9*S), (23*S, 23*S)], fill=W8, width=3*S); d.line([(23*S, 9*S), (9*S, 23*S)], fill=W8, width=3*S)
icon("Close.tga", _x)
def _gear(d, S):
    import math
    cx = cy = 16 * S
    for i in range(8):
        a = i * math.pi / 4
        x, y = cx + math.cos(a) * 11 * S, cy + math.sin(a) * 11 * S
        d.ellipse((x - 3.2*S, y - 3.2*S, x + 3.2*S, y + 3.2*S), fill=W8)
    d.ellipse((cx - 10*S, cy - 10*S, cx + 10*S, cy + 10*S), fill=W8)
    d.ellipse((cx - 4.5*S, cy - 4.5*S, cx + 4.5*S, cy + 4.5*S), fill=(255, 255, 255, 0))
icon("Gear.tga", _gear)
def _resize(d, S):
    for i in range(3):
        o = (8 + i * 7) * S
        d.line([(30*S, o), (o, 30*S)], fill=W8, width=2*S)
icon("Resize.tga", _resize)
def _grip(d, S):
    for x in (12, 20):
        for y in (9, 16, 23):
            d.ellipse(((x-2)*S, (y-2)*S, (x+2)*S, (y+2)*S), fill=W8)
icon("Grip.tga", _grip)
print("icons done")

# Notch: page colour outside a quarter circle, transparent inside. Laid over the banner's top corners
# (tinted with the window colour) so the banner follows the window's rounded corners.
S = 8; R = 16; big = Image.new("RGBA", (R * S, R * S), (255, 255, 255, 255))
ImageDraw.Draw(big).pieslice((0, 0, 2 * R * S - 1, 2 * R * S - 1), 180, 270, fill=(255, 255, 255, 0))
save(big.resize((32, 32), Image.LANCZOS).resize((32, 32)), "Notch.tga")  # top-left corner; flip with texcoords
print("notch done")
