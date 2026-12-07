"""Make the flat magenta background of Codex sprites transparent, trim and downscale.

Usage: python tools/chroma_key.py <in.png> <out.png> [--max 512]
"""
import argparse

import numpy as np
from PIL import Image

KEY = np.array([255.0, 0.0, 255.0])


def key_image(img: Image.Image) -> Image.Image:
    rgb = np.asarray(img.convert("RGB")).astype(np.float32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # How "magenta" a pixel is: red and blue high, green low.
    m = np.minimum(r, b) - g - np.abs(r - b) * 0.5
    alpha = 1.0 - np.clip((m - 70.0) / (170.0 - 70.0), 0.0, 1.0)
    # Un-mix the magenta from partly transparent edge pixels.
    a = np.maximum(alpha, 1e-3)[..., None]
    fg = (rgb - (1.0 - a) * KEY) / a
    fg = np.clip(fg, 0, 255)
    edge = (alpha > 0) & (alpha < 1)
    rgb[edge] = fg[edge]
    out = np.dstack([rgb, alpha * 255.0]).astype(np.uint8)
    return Image.fromarray(out)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--max", type=int, default=512, help="longest side after trimming")
    ap.add_argument("--pad", type=int, default=4)
    args = ap.parse_args()

    im = key_image(Image.open(args.src))
    bbox = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    if bbox:
        l, t, r, b = bbox
        im = im.crop((max(l - args.pad, 0), max(t - args.pad, 0),
                      min(r + args.pad, im.width), min(b + args.pad, im.height)))
    scale = args.max / max(im.size)
    if scale < 1:
        im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
    im.save(args.dst, optimize=True)
    print(f"{args.dst}: {im.size[0]}x{im.size[1]}")


if __name__ == "__main__":
    main()
