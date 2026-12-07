"""Draws the small particle sprites (petal, sparkle, ring) used by the effects.

Usage: python tools/make_particles.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "art" / "fx"
OUT.mkdir(parents=True, exist_ok=True)
S = 4  # supersampling


def petal() -> None:
    w, h = 48 * S, 64 * S
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    d.ellipse((4 * S, 2 * S, w - 4 * S, h - 2 * S), fill=(255, 183, 213, 255))
    d.ellipse((12 * S, 10 * S, w - 16 * S, h - 22 * S), fill=(255, 214, 230, 255))
    # notch at the tip, like a sakura petal
    d.polygon([(w / 2 - 6 * S, 0), (w / 2 + 6 * S, 0), (w / 2, 9 * S)], fill=(0, 0, 0, 0))
    im = im.resize((48, 64), Image.LANCZOS)
    im.save(OUT / "petal.png")


def sparkle() -> None:
    n = 64 * S
    im = Image.new("RGBA", (n, n))
    d = ImageDraw.Draw(im)
    c = n / 2
    pts = []
    for k in range(8):
        r = c * (0.98 if k % 2 == 0 else 0.22)
        a = math.pi / 4 * k - math.pi / 2
        pts.append((c + r * math.cos(a), c + r * math.sin(a)))
    d.polygon(pts, fill=(255, 255, 255, 255))
    glow = im.filter(ImageFilter.GaussianBlur(6 * S))
    out = Image.alpha_composite(glow, im).resize((64, 64), Image.LANCZOS)
    out.save(OUT / "sparkle.png")


def ring() -> None:
    n = 128 * S
    im = Image.new("RGBA", (n, n))
    d = ImageDraw.Draw(im)
    d.ellipse((6 * S, 6 * S, n - 6 * S, n - 6 * S), outline=(255, 255, 255, 255), width=9 * S)
    im = im.filter(ImageFilter.GaussianBlur(2 * S)).resize((128, 128), Image.LANCZOS)
    im.save(OUT / "ring.png")


if __name__ == "__main__":
    petal()
    sparkle()
    ring()
    print("wrote", ", ".join(p.name for p in sorted(OUT.glob("*.png"))))
