#!/usr/bin/env python3
"""Draws the 11 flag icons in Flags/ from simple geometric shapes (own artwork, no third-party files).

    python tools/make_flags.py

Each icon is 64x64 and shown at 9x12 in game, so emblems are deliberately simplified.
Needs Pillow.
"""
import math
import pathlib
from PIL import Image, ImageDraw

OUT = pathlib.Path(__file__).resolve().parent.parent / "Flags"
S = 512  # drawing size, scaled down to 64 afterwards


def canvas(bg=(255, 255, 255)):
    im = Image.new("RGBA", (S, S), bg + (255,))
    return im, ImageDraw.Draw(im)


def hstripes(colors, weights=None):
    im, d = canvas()
    weights = weights or [1] * len(colors)
    total, y = sum(weights), 0
    for c, w in zip(colors, weights):
        h = round(S * w / total)
        d.rectangle((0, y, S, y + h), fill=c)
        y += h
    return im, d


def vstripes(colors, weights=None):
    im, d = canvas()
    weights = weights or [1] * len(colors)
    total, x = sum(weights), 0
    for c, w in zip(colors, weights):
        wd = round(S * w / total)
        d.rectangle((x, 0, x + wd, S), fill=c)
        x += wd
    return im, d


def star(d, cx, cy, r, points, fill, inner=0.4, rot=-90):
    pts = []
    for i in range(points * 2):
        a = math.radians(rot + i * 180 / points)
        rr = r if i % 2 == 0 else r * inner
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=fill)


def union_jack(box):
    """Simplified Union Jack drawn into box = (x0, y0, x1, y1)."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    im = Image.new("RGBA", (w, h), (1, 33, 105, 255))
    d = ImageDraw.Draw(im)
    t = max(2, h // 5)
    d.line((0, 0, w, h), fill=(255, 255, 255), width=t)
    d.line((0, h, w, 0), fill=(255, 255, 255), width=t)
    d.line((0, 0, w, h), fill=(200, 16, 46), width=max(1, t // 3))
    d.line((0, h, w, 0), fill=(200, 16, 46), width=max(1, t // 3))
    d.rectangle((0, h // 2 - t // 2, w, h // 2 + t // 2), fill=(255, 255, 255))
    d.rectangle((w // 2 - t // 2, 0, w // 2 + t // 2, h), fill=(255, 255, 255))
    d.rectangle((0, h // 2 - t // 4, w, h // 2 + t // 4), fill=(200, 16, 46))
    d.rectangle((w // 2 - t // 4, 0, w // 2 + t // 4, h), fill=(200, 16, 46))
    return im


def german():
    return hstripes([(0, 0, 0), (221, 0, 0), (255, 206, 0)])[0]


def french():
    return vstripes([(0, 35, 149), (255, 255, 255), (237, 41, 57)])[0]


def italian():
    return vstripes([(0, 146, 70), (255, 255, 255), (206, 43, 55)])[0]


def russian():
    return hstripes([(255, 255, 255), (0, 57, 166), (213, 43, 30)])[0]


def spanish():
    im, d = hstripes([(170, 21, 27), (241, 191, 0), (170, 21, 27)], [1, 2, 1])
    cx, cy = int(S * 0.34), S // 2   # simplified coat of arms: shield with crown
    d.rectangle((cx - 40, cy - 34, cx + 40, cy + 20), fill=(170, 21, 27))
    d.pieslice((cx - 40, cy - 20, cx + 40, cy + 60), 0, 180, fill=(170, 21, 27))
    d.rectangle((cx - 28, cy - 22, cx + 28, cy + 2), fill=(255, 255, 255))
    d.rectangle((cx - 34, cy - 56, cx + 34, cy - 40), fill=(200, 150, 30))
    return im


def portuguese():
    im, d = canvas()
    d.rectangle((0, 0, int(S * 0.4), S), fill=(0, 102, 0))
    d.rectangle((int(S * 0.4), 0, S, S), fill=(255, 0, 0))
    cx, cy = int(S * 0.4), S // 2
    d.ellipse((cx - 70, cy - 70, cx + 70, cy + 70), outline=(255, 221, 0), width=14)
    d.rectangle((cx - 34, cy - 40, cx + 34, cy + 14), fill=(255, 255, 255), outline=(0, 0, 160), width=6)
    d.pieslice((cx - 34, cy - 20, cx + 34, cy + 48), 0, 180, fill=(255, 255, 255), outline=(0, 0, 160), width=6)
    d.rectangle((cx - 16, cy - 22, cx + 16, cy + 10), fill=(0, 0, 160))
    return im


def brazilian():
    im, d = canvas((0, 156, 59))
    d.polygon([(S // 2, int(S * 0.1)), (int(S * 0.92), S // 2), (S // 2, int(S * 0.9)), (int(S * 0.08), S // 2)], fill=(255, 223, 0))
    r = int(S * 0.2)
    d.ellipse((S // 2 - r, S // 2 - r, S // 2 + r, S // 2 + r), fill=(0, 39, 118))
    d.arc((S // 2 - r, S // 2 - r // 2, S // 2 + r, S // 2 + r * 1.2), 200, 340, fill=(255, 255, 255), width=14)
    for (dx, dy) in [(-0.45, -0.35), (-0.1, -0.55), (0.35, -0.3), (-0.5, 0.1), (0.5, 0.05), (-0.15, 0.45), (0.25, 0.4), (0.0, -0.05)]:
        star(d, S // 2 + dx * r, S // 2 + dy * r, 9, 5, (255, 255, 255))
    return im


def mexican():
    im, d = vstripes([(0, 104, 71), (255, 255, 255), (206, 17, 38)])
    cx, cy = S // 2, S // 2
    d.ellipse((cx - 38, cy - 34, cx + 38, cy + 30), fill=(139, 92, 48))          # eagle (simplified)
    d.ellipse((cx - 8, cy - 52, cx + 24, cy - 24), fill=(139, 92, 48))
    d.arc((cx - 50, cy - 30, cx + 50, cy + 50), 20, 160, fill=(0, 104, 71), width=10)  # wreath
    return im


def british():
    im, _ = canvas()
    im.paste(union_jack((0, 0, S, S)), (0, 0))
    return im


def american():
    im, d = canvas()
    h = S / 13
    for i in range(13):
        d.rectangle((0, round(i * h), S, round((i + 1) * h)), fill=(178, 34, 52) if i % 2 == 0 else (255, 255, 255))
    cw, ch = int(S * 0.5), round(h * 7)
    d.rectangle((0, 0, cw, ch), fill=(60, 59, 110))
    for row in range(5):
        for col in range(5):
            star(d, cw * (col + 0.7) / 5.4, ch * (row + 0.7) / 5.4, 14, 5, (255, 255, 255))
    return im


def oceanic():
    im, d = canvas((0, 0, 139))
    im.paste(union_jack((0, 0, S // 2, S // 2)), (0, 0))
    star(d, S * 0.25, S * 0.75, 70, 7, (255, 255, 255), inner=0.45)
    for (x, y, r) in [(0.75, 0.2, 26), (0.65, 0.45, 26), (0.85, 0.42, 26), (0.75, 0.75, 26), (0.78, 0.55, 14)]:
        star(d, S * x, S * y, r, 5 if r > 20 else 5, (255, 255, 255))
    return im


FLAGS = {"german": german, "french": french, "italian": italian, "russian": russian, "spanish": spanish,
         "portuguese": portuguese, "brazilian": brazilian, "mexican": mexican, "british": british,
         "american": american, "oceanic": oceanic}


def main():
    OUT.mkdir(exist_ok=True)
    for name, fn in FLAGS.items():
        im = fn().convert("RGBA").resize((64, 64), Image.LANCZOS)
        im.save(OUT / f"{name}.tga", format="TGA", compression=None)   # uncompressed 32-bit
        print("wrote", name)


if __name__ == "__main__":
    main()
