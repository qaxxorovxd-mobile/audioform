"""Renders the Audioform icon pixel-perfect at every size it ships in.

The design is the original one (white squircle, seven rounded bars with a
blue -> violet gradient, soft lavender wave). Geometry lives on a 1024 grid;
at each target size bar edges are snapped to whole pixels and the image is
rendered with 8x supersampling, so borders stay crisp from 20 px to 1024 px.

Usage: python tool/make_icons.py
"""

import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SS = 8  # supersampling factor

BARS = [  # (center x, width, height) on the 1024 grid, centered at y = 512
    (136, 64, 97),
    (242, 68, 187),
    (365, 96, 353),
    (512, 104, 554),
    (659, 96, 321),
    (782, 68, 168),
    (888, 64, 90),
]
STOPS = [(0.0, (0x1E, 0x9B, 0xFF)), (0.55, (0x3B, 0x5B, 0xFE)), (1.0, (0x8B, 0x4D, 0xFF))]


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def grad_color(t):
    t = max(0.0, min(1.0, t))
    for (p0, c0), (p1, c1) in zip(STOPS, STOPS[1:]):
        if t <= p1:
            return lerp(c0, c1, (t - p0) / (p1 - p0))
    return STOPS[-1][1]


def gradient(size, box):
    """Diagonal bar gradient (top-left blue -> bottom-right violet) over box."""
    w = h = size
    x0, y0, x1, y1 = box
    small = 256
    g = Image.new("RGB", (small, small))
    px = g.load()
    # direction vector of Flutter Alignment(-0.8,-1) -> (0.8,1)
    dx, dy = 0.8 * (x1 - x0), 1.0 * (y1 - y0)
    L2 = dx * dx + dy * dy
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    for j in range(small):
        for i in range(small):
            X, Y = i / (small - 1) * w, j / (small - 1) * h
            t = ((X - cx) * dx + (Y - cy) * dy) / L2 + 0.5
            px[i, j] = grad_color(t)
    return g.resize((w, h), Image.BICUBIC)


def squircle_points(size, n=5.0, inset=0.0, steps=720):
    a = size / 2 - inset
    c = size / 2
    pts = []
    for k in range(steps):
        th = 2 * math.pi * k / steps
        ct, st = math.cos(th), math.sin(th)
        x = a * math.copysign(abs(ct) ** (2 / n), ct)
        y = a * math.copysign(abs(st) ** (2 / n), st)
        pts.append((c + x, c + y))
    return pts


def snapped_bars(px_size, scale=1.0, offset=0.0):
    """Bar rects in target pixels, snapped to the pixel grid (symmetric)."""
    k = px_size / 1024 * scale
    cy = offset + 512 * k
    rects = []
    for cx, w, h in BARS:
        cxp = offset + cx * k
        wp = max(1, round(w * k))
        hp = max(wp, round(h * k))
        left = round(cxp - wp / 2)
        top = round(cy - hp / 2)
        rects.append((left, top, left + wp, top + hp))
    return rects


def draw_bars(img_ss, rects, fill_img_ss=None, color=None):
    """Draw rounded bars (rects in target px) on a supersampled canvas."""
    mask = Image.new("L", img_ss.size, 0)
    d = ImageDraw.Draw(mask)
    for l, t, r, b in rects:
        L, T, R, B = l * SS, t * SS, r * SS, b * SS
        rad = (R - L) / 2
        d.rounded_rectangle([L, T, R - 1, B - 1], radius=rad, fill=255)
    if color is not None:
        layer = Image.new("RGBA", img_ss.size, color)
    else:
        layer = fill_img_ss.convert("RGBA")
    img_ss.paste(layer, (0, 0), mask)


def background(size_ss, clip_pts=None):
    """White -> faint lavender tile with the soft wave of the original icon."""
    w = size_ss
    bg = Image.new("RGBA", (w, w))
    top, bot = (0xFF, 0xFF, 0xFF), (0xF3, 0xF4, 0xFD)
    col = Image.new("RGB", (1, 256))
    for j in range(256):
        col.putpixel((0, j), lerp(top, bot, j / 255))
    bg.paste(col.resize((w, w), Image.BICUBIC), (0, 0))
    wave = Image.new("L", (w, w), 0)
    d = ImageDraw.Draw(wave)
    s = w / 1024

    def cubic(p0, p1, p2, p3, n=80):
        return [
            (
                (1 - t) ** 3 * p0[0] + 3 * (1 - t) ** 2 * t * p1[0] + 3 * (1 - t) * t * t * p2[0] + t ** 3 * p3[0],
                (1 - t) ** 3 * p0[1] + 3 * (1 - t) ** 2 * t * p1[1] + 3 * (1 - t) * t * t * p2[1] + t ** 3 * p3[1],
            )
            for t in (i / n for i in range(n + 1))
        ]

    pts = cubic((170, 1024), (330, 860), (560, 800), (760, 660)) + cubic(
        (760, 660), (900, 560), (980, 420), (1024, 300)
    )
    pts += [(1024, 1024)]
    d.polygon([(x * s, y * s) for x, y in pts], fill=int(255 * 0.35))
    lav = Image.new("RGBA", (w, w), (0xDD, 0xE1, 0xFA, 255))
    bg.paste(lav, (0, 0), wave)
    if clip_pts:
        m = Image.new("L", (w, w), 0)
        ImageDraw.Draw(m).polygon(clip_pts, fill=255)
        out = Image.new("RGBA", (w, w), (0, 0, 0, 0))
        out.paste(bg, (0, 0), m)
        return out
    return bg


def set_ss(px):
    global SS
    SS = 8 if px <= 200 else (4 if px <= 600 else 3)


def render_full(px, shape="square", margin=0.0):
    """Icon with tile. shape: square (iOS, full-bleed), squircle, circle."""
    set_ss(px)
    S = px * SS
    inset = margin * S
    if shape == "square":
        canvas = background(S)
    else:
        if shape == "squircle":
            pts = squircle_points(S, n=5.0, inset=inset)
        else:
            r = S / 2 - inset
            pts = [(S / 2 + r * math.cos(a), S / 2 + r * math.sin(a))
                   for a in (2 * math.pi * k / 720 for k in range(720))]
        canvas = background(S, pts)
    content_scale = 1.0 - 2 * margin
    rects = snapped_bars(px, scale=content_scale, offset=margin * px)
    g = gradient(S, (104 * S / 1024, 235 * S / 1024, 920 * S / 1024, 789 * S / 1024))
    draw_bars(canvas, rects, fill_img_ss=g)
    out = canvas.resize((px, px), Image.LANCZOS)
    if shape == "square":
        out = out.convert("RGB")  # iOS: no alpha allowed
    return out


def render_adaptive_fg(px, mono=False):
    """Adaptive-icon foreground: 108dp canvas, bars inside the 66dp safe zone."""
    set_ss(px)
    S = px * SS
    canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # Icon art (1024 grid) maps to the central 72dp of the 108dp canvas.
    scale = 72 / 108
    offset = px * (1 - scale) / 2
    rects = snapped_bars(px, scale=scale, offset=offset)
    if mono:
        draw_bars(canvas, rects, color=(255, 255, 255, 255))
    else:
        g = gradient(S, (offset * SS + 104 * scale * SS * px / 1024, offset * SS + 235 * scale * SS * px / 1024,
                         offset * SS + 920 * scale * SS * px / 1024, offset * SS + 789 * scale * SS * px / 1024))
        draw_bars(canvas, rects, fill_img_ss=g)
    return canvas.resize((px, px), Image.LANCZOS)


def render_adaptive_bg(px):
    set_ss(px)
    S = px * SS
    return background(S).resize((px, px), Image.LANCZOS).convert("RGB")


def main():
    res = os.path.join(ROOT, "android", "app", "src", "main", "res")
    dens = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for name, f in dens.items():
        d = os.path.join(res, f"mipmap-{name}")
        os.makedirs(d, exist_ok=True)
        legacy = round(48 * f)
        # Legacy launcher: squircle with the standard 2dp (≈4%) keyline margin.
        render_full(legacy, "squircle", margin=1 / 24).save(os.path.join(d, "ic_launcher.png"), optimize=True)
        render_full(legacy, "circle", margin=1 / 24).save(os.path.join(d, "ic_launcher_round.png"), optimize=True)
        fg = round(108 * f)
        render_adaptive_fg(fg).save(os.path.join(d, "ic_launcher_foreground.png"), optimize=True)
        render_adaptive_fg(fg, mono=True).save(os.path.join(d, "ic_launcher_monochrome.png"), optimize=True)
        render_adaptive_bg(fg).save(os.path.join(d, "ic_launcher_background.png"), optimize=True)
        # Splash (Android 12+ uses the adaptive icon; older uses this image).
        render_full(round(96 * f), "squircle", margin=0).save(os.path.join(d, "launch_image.png"), optimize=True)

    anydpi = os.path.join(res, "mipmap-anydpi-v26")
    os.makedirs(anydpi, exist_ok=True)
    xml = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
"""
    for n in ("ic_launcher.xml", "ic_launcher_round.xml"):
        with open(os.path.join(anydpi, n), "w", encoding="utf-8") as fh:
            fh.write(xml)

    # iOS: full-bleed square, the system applies the mask.
    ios = os.path.join(ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    with open(os.path.join(ios, "Contents.json"), encoding="utf-8") as fh:
        contents = json.load(fh)
    for img in contents["images"]:
        fn = img.get("filename")
        if not fn:
            continue
        base = float(img["size"].split("x")[0])
        scale = int(img["scale"].replace("x", ""))
        px = round(base * scale)
        render_full(px, "square").save(os.path.join(ios, fn), optimize=True)

    brand = os.path.join(ROOT, "assets", "brand")
    os.makedirs(brand, exist_ok=True)
    render_full(1024, "square").save(os.path.join(brand, "icon_1024.png"), optimize=True)
    render_full(512, "squircle", margin=0).save(os.path.join(brand, "icon_rounded_512.png"), optimize=True)
    print("icons written")


if __name__ == "__main__":
    main()
