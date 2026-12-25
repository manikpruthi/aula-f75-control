#!/usr/bin/env python3
"""Generates a crisp macOS AppIcon.icns for Aula F75 Control using Pillow."""
import os
import shutil
import subprocess
import tempfile
from PIL import Image, ImageDraw

SIZE = 1024

def draw_icon(size: int) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Rounded macOS squircle-style badge
    pad = int(size * 0.08)
    r = int(size * 0.21)
    d.rounded_rectangle([pad, pad, size - pad, size - pad], radius=r, fill=(24, 28, 36, 255))
    d.rounded_rectangle(
        [pad + 6, pad + 6, size - pad - 6, size - pad - 6],
        radius=r - 4,
        outline=(80, 195, 255, 110),
        width=6,
    )

    # Keyboard frame
    kx0, ky0 = int(size * 0.16), int(size * 0.30)
    kx1, ky1 = int(size * 0.84), int(size * 0.72)
    d.rounded_rectangle([kx0, ky0, kx1, ky1], radius=40, fill=(40, 46, 58, 255), outline=(96, 110, 134, 255), width=6)

    # Side light strip (F75 signature bar)
    d.rounded_rectangle([kx0 + 18, ky0 + 28, kx0 + 30, ky1 - 28], radius=6, fill=(0, 220, 255, 240))

    # Keycaps (4 rows)
    palette = [
        (0, 210, 255, 235),
        (56, 170, 255, 235),
        (120, 135, 255, 235),
        (195, 110, 255, 235),
        (255, 165, 70, 235),
    ]
    rows = 4
    cols = 8
    inner_x0 = kx0 + 52
    inner_x1 = kx1 - 44
    inner_y0 = ky0 + 36
    inner_y1 = ky1 - 36
    gap = 14
    cw = (inner_x1 - inner_x0 - gap * (cols - 1)) / cols
    ch = (inner_y1 - inner_y0 - gap * (rows - 1)) / rows

    for row in range(rows):
        for col in range(cols):
            # Bottom row spacebar spanning cols 2..5
            if row == 3 and col in (3, 4, 5):
                continue
            x0 = inner_x0 + col * (cw + gap)
            y0 = inner_y0 + row * (ch + gap)
            x1 = x0 + cw
            y1 = y0 + ch
            if row == 3 and col == 2:
                x1 = inner_x0 + 5 * (cw + gap) + cw
            # Top-right rotary knob
            if row == 0 and col == 7:
                cx = (x0 + x1) / 2
                cy = (y0 + y1) / 2
                kr = min(cw, ch) * 0.56
                d.ellipse([cx - kr, cy - kr, cx + kr, cy + kr], fill=(225, 230, 240, 255), outline=(0, 210, 255, 255), width=6)
                continue

            accent = palette[(col + row) % len(palette)] if (row == 0 or (row == 3 and col == 2)) else None
            d.rounded_rectangle([x0, y0, x1, y1], radius=12, fill=(58, 66, 82, 255), outline=accent or (84, 94, 114, 255), width=4)
            if accent:
                d.rounded_rectangle([x0 + 8, y1 - 12, x1 - 8, y1 - 5], radius=3, fill=accent)

    return img

def main():
    out_icns = os.path.join(os.path.dirname(os.path.dirname(__file__)), "Resources", "AppIcon.icns")
    os.makedirs(os.path.dirname(out_icns), exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="aula-icon-")
    iconset = os.path.join(tmp, "AppIcon.iconset")
    os.makedirs(iconset)
    try:
        base = draw_icon(SIZE)
        for s in (16, 32, 128, 256, 512):
            base.resize((s, s), Image.Resampling.LANCZOS).save(os.path.join(iconset, f"icon_{s}x{s}.png"))
            base.resize((s * 2, s * 2), Image.Resampling.LANCZOS).save(os.path.join(iconset, f"icon_{s}x{s}@2x.png"))
        subprocess.run(["iconutil", "-c", "icns", iconset, "-o", out_icns], check=True)
        print(f"Generated {out_icns}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

if __name__ == "__main__":
    main()
