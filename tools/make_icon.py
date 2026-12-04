# Original app icon: a gold six-point star with a sword over a dark shield.
import math, sys
from PIL import Image, ImageDraw, ImageFilter
S = 1024
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
cx, cy = S / 2, S / 2
# shield outline
def shield(scale):
    w = 400 * scale
    top = 130 + (1 - scale) * 300
    mid = 560
    bot = 940 - (1 - scale) * 500
    right = [(cx + w * t, top - 30 * math.sin(math.pi * (0.5 + t / 2)) + 30) for t in [i / 20 for i in range(21)]]
    right += [(cx + w * (1 - t) ** 0.8, mid + (bot - mid) * t ** 1.3) for t in [i / 40 for i in range(1, 41)]]
    left = [(2 * cx - x, y) for (x, y) in reversed(right)]
    return right + left
d.polygon(shield(1.0), fill=(226, 184, 90, 255))
d.polygon(shield(0.93), fill=(14, 18, 40, 255))
d.polygon(shield(0.88), fill=(24, 30, 66, 255))
# glow
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse((cx - 260, cy - 300, cx + 260, cy + 220), fill=(120, 150, 255, 110))
glow = glow.filter(ImageFilter.GaussianBlur(70))
img = Image.alpha_composite(img, Image.composite(glow, Image.new("RGBA", (S, S)), img.split()[3]))
d = ImageDraw.Draw(img)
# sword
sx = cx
d.polygon([(sx - 26, 300), (sx + 26, 300), (sx + 26, 760), (sx, 820), (sx - 26, 760)], fill=(230, 232, 240, 255))
d.polygon([(sx - 6, 300), (sx + 6, 300), (sx + 6, 780), (sx - 6, 780)], fill=(170, 176, 196, 255))
d.rounded_rectangle((sx - 130, 270, sx + 130, 306), 14, fill=(226, 184, 90, 255))
d.rectangle((sx - 18, 160, sx + 18, 270), fill=(120, 72, 40, 255))
d.ellipse((sx - 34, 120, sx + 34, 188), fill=(226, 184, 90, 255))
# six-point star behind the cross-guard
def star(cx, cy, r1, r2, n=6, rot=-math.pi / 2):
    pts = []
    for i in range(2 * n):
        r = r1 if i % 2 == 0 else r2
        a = rot + i * math.pi / n
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts
d.polygon(star(cx, 470, 150, 58), fill=(255, 214, 120, 255))
d.polygon(star(cx, 470, 92, 36), fill=(255, 244, 205, 255))
out = sys.argv[1]
img.resize((256, 256), Image.LANCZOS).save(out + "/icon.png")
img.save(out + "/icon.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
img.resize((512, 512), Image.LANCZOS).save(out + "/icon_preview.png")
