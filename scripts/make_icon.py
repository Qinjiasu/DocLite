"""Render the DocLite app icon: a white document with a blue down-arrow on a deep archive-blue tile.
App Store wants a 1024 × 1024 opaque PNG with no rounded corners, no transparency.

    python3 scripts/make_icon.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUT = ROOT / "Resources" / "AppIcon-1024.png"
ASSETS = ROOT / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon-1024.png"
WEB = ROOT / "docs" / "icon.png"

S = 2  # supersample
SIZE = 1024 * S


def hex_rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def rounded_mask(size, box, radius):
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle(box, radius=radius, fill=255)
    return mask


def main():
    # diagonal archive-blue gradient
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    t = np.clip((xx + yy) / (2 * SIZE), 0, 1)[..., None]
    top = np.array(hex_rgb("#3A6EF2"), dtype=np.float32)
    bottom = np.array(hex_rgb("#14308C"), dtype=np.float32)
    base = top * (1 - t) + bottom * t

    # soft highlight top-left
    cx, cy = SIZE * 0.24, SIZE * 0.18
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (SIZE * 0.8)
    glow = np.clip(1 - dist, 0, 1) ** 2
    base += glow[..., None] * np.array([36, 44, 60], dtype=np.float32)

    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB").convert("RGBA")

    # faint concentric rings
    overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    for r, alpha in ((0.64, 22), (0.78, 14), (0.92, 9)):
        rad = SIZE * r
        od.ellipse([SIZE / 2 - rad, SIZE / 2 - rad, SIZE / 2 + rad, SIZE / 2 + rad],
                   outline=(255, 255, 255, alpha), width=int(SIZE * 0.010))
    img = Image.alpha_composite(img, overlay)

    # back sheet (tilted, translucent outline)
    back = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    bd = ImageDraw.Draw(back)
    bw, bh = 430 * S, 540 * S
    bx = SIZE / 2 - bw / 2 + 38 * S
    by = SIZE / 2 - bh / 2 - 14 * S
    bd.rounded_rectangle([bx, by, bx + bw, by + bh], radius=40 * S,
                         outline=(255, 255, 255, 95), width=int(12 * S))
    back = back.rotate(-7, resample=Image.BICUBIC, center=(SIZE / 2, SIZE / 2))
    img = Image.alpha_composite(img, back)

    # front page with dog-eared top-right corner
    page_w, page_h = 400 * S, 520 * S
    px0 = SIZE / 2 - page_w / 2
    py0 = SIZE / 2 - page_h / 2 + 4 * S
    px1, py1 = px0 + page_w, py0 + page_h
    fold = 112 * S
    page = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    pd = ImageDraw.Draw(page)

    # soft shadow under the page
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([px0, py0 + 26 * S, px1, py1 + 26 * S], radius=38 * S, fill=(8, 16, 48, 140))
    shadow = shadow.filter(ImageFilter.GaussianBlur(26 * S))
    img = Image.alpha_composite(img, shadow)

    body = [(px0 + 38 * S, py0), (px1 - fold, py0), (px1, py0 + fold),
            (px1, py1 - 38 * S), (px1 - 38 * S, py1), (px0 + 38 * S, py1), (px0, py1 - 38 * S), (px0, py0 + 38 * S)]
    pd.polygon(body, fill=(250, 251, 255, 255))
    # dog-ear fold
    pd.polygon([(px1 - fold, py0), (px1 - fold, py0 + fold), (px1, py0 + fold)], fill=(196, 212, 255, 255))
    img = Image.alpha_composite(img, page)

    # text bars on the page
    bars = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    bdr = ImageDraw.Draw(bars)
    blue = (42, 92, 230, 255)
    soft = (176, 190, 214, 255)
    bdr.rounded_rectangle([px0 + 62 * S, py0 + 104 * S, px0 + 228 * S, py0 + 130 * S], radius=13 * S, fill=blue)
    for i, w in enumerate((276, 230, 190)):
        yy0 = py0 + 178 * S + i * 46 * S
        bdr.rounded_rectangle([px0 + 62 * S, yy0, px0 + 62 * S + w * S, yy0 + 20 * S], radius=10 * S, fill=soft)
    img = Image.alpha_composite(img, bars)

    # blue circular down-arrow badge over the bottom of the page
    badge_r = 104 * S
    bcx, bcy = SIZE / 2, py1 - 44 * S
    badge = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    dd = ImageDraw.Draw(badge)
    dd.ellipse([bcx - badge_r, bcy - badge_r, bcx + badge_r, bcy + badge_r], fill=blue)
    # ring around badge for separation from the page
    dd.ellipse([bcx - badge_r - 10 * S, bcy - badge_r - 10 * S, bcx + badge_r + 10 * S, bcy + badge_r + 10 * S],
               outline=(250, 251, 255, 255), width=int(12 * S))
    # arrow shaft + head
    white = (255, 255, 255, 255)
    dd.rounded_rectangle([bcx - 16 * S, bcy - 58 * S, bcx + 16 * S, bcy + 16 * S], radius=16 * S, fill=white)
    dd.polygon([(bcx - 54 * S, bcy + 2 * S), (bcx + 54 * S, bcy + 2 * S), (bcx, bcy + 58 * S)], fill=white)
    # baseline under arrow
    dd.rounded_rectangle([bcx - 58 * S, bcy + 70 * S, bcx + 58 * S, bcy + 84 * S], radius=7 * S, fill=white)
    img = Image.alpha_composite(img, badge)

    final = img.convert("RGB").resize((1024, 1024), Image.LANCZOS)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    final.save(OUT)
    ASSETS.parent.mkdir(parents=True, exist_ok=True)
    final.save(ASSETS)
    WEB.parent.mkdir(parents=True, exist_ok=True)
    final.resize((512, 512), Image.LANCZOS).save(WEB)
    print("wrote", OUT, ASSETS, WEB)


if __name__ == "__main__":
    main()
