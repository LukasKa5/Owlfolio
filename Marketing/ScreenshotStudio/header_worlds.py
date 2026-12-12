"""Ten more brand worlds, made for the App Store's header video (3840 × 1646) and the icon, each showing at a glance
that Owlfolio is a portfolio tracker: the app's own pieces live in the world, not on top of it.

Every header frame carries the same five app elements, so the worlds compare fairly:
  1. The price line: one stock's line drawn across the whole world, dipping into
  2. the buy zone: the app's mint band, which brightens when the line enters it, where
  3. the alert lands: Owlfolio's real notification,
  4. a glass portfolio widget with the total and its sparkline, and
  5. the iPhone with the real Home screen, Dippy standing on it.

Each board shows the header frame, the icon on the same world, and the world alone. `storyboard.png` shows how the
video plays, second by second, in the world picked as the favorite.

Run:  python3 Marketing/ScreenshotStudio/header_worlds.py Marketing/ScreenshotStudio/Raw Marketing
Writes Marketing/Concepts/HeaderWorlds/<key>.png, overview.png and storyboard.png.
"""

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import compose as C
import creator_kit as K

HW, HH = 3840, 1646
NAVY = (10, 27, 46)
DEEP = (6, 16, 30)
MINT = (47, 230, 160)
GREEN = (6, 125, 85)
AMBER = (255, 178, 36)
RED = (236, 84, 84)
FEATHER = (238, 243, 248)
BLUE = (200, 214, 230)


# MARK: - Drawing helpers

def gradient(w, h, stops, horizontal=False):
    """A smooth vertical (or horizontal) gradient through (position, color) stops, with a hair of grain."""
    n = w if horizontal else h
    t = np.linspace(0, 1, n)
    channels = [np.interp(t, [p for p, _ in stops], [c[i] for _, c in stops]) for i in range(3)]
    line = np.stack(channels, -1)
    image = np.repeat(line[None, :, :], h, 0) if horizontal else np.repeat(line[:, None, :], w, 1)
    image += np.random.default_rng(3).normal(0, 1.2, image.shape)
    return Image.fromarray(np.clip(image, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def glow_layer(size, draw, blur):
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    draw(ImageDraw.Draw(layer))
    return layer.filter(ImageFilter.GaussianBlur(blur))


def price_series(n=180, seed=7):
    """A believable stock: drifting up, a sharp dip into the zone around 70% of the way, then recovering."""
    rng = random.Random(seed)
    values, v = [], 0.0
    for i in range(n):
        t = i / (n - 1)
        trend = 0.35 * t
        dip = -0.55 * math.exp(-((t - 0.7) / 0.07) ** 2)
        v += rng.gauss(0, 0.018)
        values.append(trend + dip + v * 0.6)
    lo, hi = min(values), max(values)
    return [(x - lo) / (hi - lo) for x in values]


def line_points(w, top, bottom, left=0, right=None, seed=7):
    right = w if right is None else right
    s = price_series(seed=seed)
    return [(left + (right - left) * i / (len(s) - 1), bottom - (bottom - top) * v) for i, v in enumerate(s)]


def draw_price(canvas, pts, color, width, glow=0.8, zone=None, zone_color=MINT, marks=True):
    """The price line with a soft glow, and the buy zone as the app draws it: a band with crisp edges."""
    size = canvas.size
    if zone:
        y0, y1 = zone
        band = Image.new("RGBA", size, (0, 0, 0, 0))
        d = ImageDraw.Draw(band)
        d.rectangle((0, y0, size[0], y1), fill=zone_color + (46,))
        d.line((0, y0, size[0], y0), fill=zone_color + (200,), width=5)
        d.line((0, y1, size[0], y1), fill=zone_color + (200,), width=5)
        canvas.alpha_composite(band)
    if glow:
        canvas.alpha_composite(glow_layer(size, lambda d: d.line(pts, fill=color + (round(150 * glow),), width=width * 5, joint="curve"), width * 3))
    line = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(line).line(pts, fill=color + (255,), width=width, joint="curve")
    canvas.alpha_composite(line)
    # The lowest point, where it entered the zone: a dot with a ring, as the app marks it.
    low = max(pts, key=lambda p: p[1])
    if not marks:
        return low
    d = ImageDraw.Draw(canvas)
    d.ellipse((low[0] - 26, low[1] - 26, low[0] + 26, low[1] + 26), outline=color + (170,), width=5)
    d.ellipse((low[0] - 12, low[1] - 12, low[0] + 12, low[1] + 12), fill=color + (255,))
    return low


def glass_widget(dark=True, scale=2.2):
    """The Portfolio widget as glass: the total, today's move and a sparkline, in the app's widget layout."""
    w, h = round(338 * scale), round(158 * scale)
    card = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    fill = (12, 30, 52, 214) if dark else (255, 255, 255, 200)
    ink = (255, 255, 255) if dark else NAVY
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=round(24 * scale), fill=fill, outline=(255, 255, 255, 50), width=2)
    pad = round(16 * scale)
    d.text((pad, pad), "Portfolio", font=C.font(C.ROUNDED, round(15 * scale), "Semibold"), fill=ink + (200,))
    d.text((pad, pad + round(24 * scale)), "$122,065", font=C.font(C.ROUNDED, round(34 * scale), "Bold"), fill=ink)
    d.text((pad, pad + round(66 * scale)), "+$554.13 today", font=C.font(C.ROUNDED, round(14 * scale), "Semibold"), fill=MINT if dark else GREEN)
    pts = line_points(w, h * 0.3, h * 0.82, left=w * 0.55, right=w - pad, seed=3)
    d.line(pts, fill=(MINT if dark else GREEN) + (255,), width=round(2.4 * scale), joint="curve")
    return card


def phone(site, height):
    image = Image.open(site / "phone-home.webp").convert("RGBA")
    return image.resize((round(image.width * height / image.height), height), Image.LANCZOS)


def notification(raw):
    icon = Image.open(raw / "app-icon.png").convert("RGBA")
    return K.notification(icon, "NVDA entered your buy zone", "Now $211.38, inside $205–$217. Your plan: buy 3 shares.", "now", scale=3)


# MARK: - The ten worlds. Each draws only its own setting, at any size; the app elements come after.

def night_ledger(w, h):
    """Deep navy chart paper: fine ledger lines and every fifth one brighter, like the app's chart grid at night.
    Quiet enough for the icon's white to glow, and unmistakably about markets."""
    c = gradient(w, h, [(0, (13, 34, 58)), (1, DEEP)])
    d = ImageDraw.Draw(c)
    step = max(24, round(h / 18))
    for i, y in enumerate(range(0, h, step)):
        d.line((0, y, w, y), fill=(120, 170, 210, 18 if i % 5 else 44), width=2)
    for i, x in enumerate(range(0, w, step)):
        d.line((x, 0, x, h), fill=(120, 170, 210, 10 if i % 5 else 26), width=2)
    return c


def candle_forest(w, h):
    """Dippy's forest, but every fir is a candlestick: green ones and a few red, standing on the horizon at dusk. The
    app's forest and a stock chart in one picture."""
    c = gradient(w, h, [(0, (16, 42, 70)), (0.6, (40, 92, 118)), (1, (14, 36, 52))])
    d = ImageDraw.Draw(c)
    rng = random.Random(11)
    base = h * 0.94
    x = -20
    while x < w + 40:
        body = rng.uniform(0.12, 0.42) * h
        width = max(14, round(h * 0.028))
        up = rng.random() > 0.22
        color = (24, 58, 74) if up else (64, 40, 58)
        top = base - body
        d.line((x + width / 2, top - body * 0.25, x + width / 2, base), fill=color, width=max(3, width // 5))
        d.rounded_rectangle((x, top, x + width, base - body * 0.15), radius=4, fill=color)
        x += width + rng.uniform(6, 22)
    d.rectangle((0, base, w, h), fill=(10, 26, 38))
    return c


def constellation(w, h):
    """The night sky, where the brightest stars join into a price chart, like a constellation. Owls and night, markets
    and lines, without a moon."""
    c = gradient(w, h, [(0, (6, 14, 30)), (1, (16, 38, 66))])
    d = ImageDraw.Draw(c)
    rng = random.Random(5)
    for _ in range(int(w * h / 9000)):
        x, y, r = rng.uniform(0, w), rng.uniform(0, h), rng.choice([1.2, 1.8, 2.6])
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, rng.randint(40, 150)))
    pts = line_points(w, h * 0.22, h * 0.62, left=w * 0.05, right=w * 0.95, seed=21)[::12]
    d.line(pts, fill=(200, 225, 255, 70), width=3)
    for x, y in pts:
        d.ellipse((x - 7, y - 7, x + 7, y + 7), fill=(255, 255, 255, 230))
    return c


def swiss_zone(w, h):
    """The product idea as a poster: warm white paper, and nothing on it but a buy zone, two mint lines. Swiss,
    calm, Apple's product-page white."""
    c = gradient(w, h, [(0, (250, 250, 247)), (1, (240, 243, 246))])
    return c


def feather_chart(w, h):
    """One of Dippy's feathers, enormous, its shaft a rising price line and its barbs the day's moves, white on feather
    blue."""
    c = gradient(w, h, [(0, (226, 236, 246)), (1, (205, 222, 238))])
    d = ImageDraw.Draw(c)
    pts = line_points(w, h * 0.18, h * 0.78, left=-w * 0.05, right=w * 1.05, seed=9)
    for i in range(0, len(pts) - 1, 2):
        x, y = pts[i]
        x2, y2 = pts[i + 1]
        angle = math.atan2(y2 - y, x2 - x)
        for side in (-1, 1):
            length = h * 0.18 * (0.6 + 0.4 * math.sin(i / 9))
            a = angle + side * 1.15
            d.line((x, y, x + math.cos(a) * length, y + math.sin(a) * length), fill=(255, 255, 255, 70), width=3)
    d.line(pts, fill=(255, 255, 255, 255), width=12, joint="curve")
    return c


def mint_mist(w, h):
    """Soft daylight mist in the app's greens: big pools of mint, teal and feather blue, the way iOS wallpapers glow,
    for frosted glass widgets to float in."""
    c = gradient(w, h, [(0, (236, 248, 244)), (1, (214, 238, 232))])
    pools = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(pools)
    for cx, cy, r, color in [(0.18, 0.3, 0.5, (120, 230, 190, 120)), (0.62, 0.75, 0.6, (80, 190, 200, 90)),
                             (0.9, 0.2, 0.45, (170, 210, 240, 110))]:
        d.ellipse((w * cx - h * r, h * cy - h * r, w * cx + h * r, h * cy + h * r), fill=color)
    c.alpha_composite(pools.filter(ImageFilter.GaussianBlur(h * 0.18)))
    return c


def candle_skyline(w, h):
    """Dawn over a city whose skyline is candlesticks: tall green towers and short red ones, lit windows here and
    there. Money, mornings, and Dippy's early check."""
    c = gradient(w, h, [(0, (24, 52, 92)), (0.55, (92, 140, 170)), (0.8, (238, 190, 150)), (1, (250, 214, 170))])
    d = ImageDraw.Draw(c)
    rng = random.Random(8)
    x = 0
    while x < w:
        bw = rng.uniform(0.03, 0.06) * h * 1.6
        bh = rng.uniform(0.18, 0.5) * h
        top = h - bh
        d.rectangle((x, top, x + bw, h), fill=(22, 44, 68))
        d.line((x + bw / 2, top - bh * 0.12, x + bw / 2, top), fill=(22, 44, 68), width=6)
        for wy in range(int(top + 20), h - 10, 34):
            for wx in range(int(x + 12), int(x + bw - 12), 30):
                if rng.random() < 0.16:
                    d.rectangle((wx, wy, wx + 12, wy + 16), fill=(255, 214, 140, 210))
        x += bw + rng.uniform(4, 18)
    return c


def price_snow(w, h):
    """A bright Arctic morning, where snowy owls live: soft drifts, and in the snow a single track that is a price
    line, as if Dippy had walked it."""
    c = gradient(w, h, [(0, (214, 228, 242)), (0.6, (240, 245, 250)), (1, (252, 253, 255))])
    d = ImageDraw.Draw(c)
    for i, (y, color) in enumerate([(0.62, (228, 236, 246)), (0.74, (240, 245, 251)), (0.86, (255, 255, 255))]):
        pts = [(x, h * y + math.sin(x / w * 6 + i) * h * 0.03) for x in range(0, w + 40, 40)]
        d.polygon(pts + [(w, h), (0, h)], fill=color)
    rng = random.Random(4)
    for _ in range(int(w * h / 14000)):
        x, y, r = rng.uniform(0, w), rng.uniform(0, h * 0.7), rng.uniform(2, 5)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, 200))
    return c


def aurora_line(w, h):
    """The northern lights over the Arctic, but the aurora's ribbon is the price line itself, mint fading into teal,
    curtains hanging from it."""
    c = gradient(w, h, [(0, (5, 12, 26)), (1, (12, 34, 52))])
    pts = line_points(w, h * 0.2, h * 0.55, seed=31)
    curtain = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(curtain)
    for x, y in pts[::1]:
        d.line((x, y, x, y + h * 0.38), fill=MINT + (70,), width=max(6, round(w / len(pts))))
    c.alpha_composite(curtain.filter(ImageFilter.GaussianBlur(h * 0.02)))
    # The curtains fade downward, as real aurora does.
    fade = gradient(w, h, [(0, (5, 12, 26)), (0.5, (5, 12, 26)), (1, (12, 34, 52))])
    fade.putalpha(Image.linear_gradient("L").resize((w, h)).point(lambda v: max(0, v - 90) * 1.6))
    c.alpha_composite(fade)
    return c


def paper_hills(w, h):
    """Cut paper in Dippy's whites and feather blues: five layered hills, each edge a smoothed price line, with real
    paper shadows. Hand-made, warm, unmistakably charts."""
    c = gradient(w, h, [(0, (246, 249, 252)), (1, (232, 239, 247))])
    colors = [(222, 232, 243), (205, 220, 236), (186, 206, 228), (162, 190, 218), (60, 98, 140)]
    for i, color in enumerate(colors):
        pts = line_points(w, h * (0.25 + i * 0.12), h * (0.55 + i * 0.1), seed=40 + i)[::3]
        shape = pts + [(w, h), (0, h)]
        shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ImageDraw.Draw(shadow).polygon([(x, y - 10) for x, y in shape[:-2]] + shape[-2:], fill=(20, 40, 70, 60))
        c.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(18)))
        ImageDraw.Draw(c).polygon(shape, fill=color)
    return c


# key, title, world, dark (ink on it), line color, how the price line sits
WORLDS = [
    ("16-night-ledger", "Night Ledger", night_ledger, True, MINT),
    ("17-candle-forest", "Candle Forest", candle_forest, True, MINT),
    ("18-constellation", "Constellation", constellation, True, (220, 236, 255)),
    ("19-swiss-zone", "Swiss Zone", swiss_zone, False, NAVY),
    ("20-feather-chart", "Feather Chart", feather_chart, False, NAVY),
    ("21-mint-mist", "Mint Mist", mint_mist, False, GREEN),
    ("22-candle-skyline", "Candle Skyline", candle_skyline, True, MINT),
    ("23-price-snow", "Price Snow", price_snow, False, NAVY),
    ("24-aurora-line", "Aurora Line", aurora_line, True, MINT),
    ("25-paper-hills", "Paper Hills", paper_hills, False, NAVY),
]


def header(world, dark, color, raw, site, stage=1.0):
    """The header frame at `stage` (0 to 1) of the video: the line draws across, the zone brightens as the line
    enters it, the alert lands, the widget and phone rise, and Dippy lands on the phone."""
    canvas = world(HW, HH)
    pts = line_points(HW, HH * 0.24, HH * 0.78, left=HW * 0.04, right=HW * 0.62, seed=7)
    low = max(pts, key=lambda p: p[1])
    zone = (low[1] - HH * 0.11, low[1] + HH * 0.04)
    shown = pts[: max(2, round(len(pts) * min(1, stage / 0.45)))]
    entered = stage >= 0.32
    draw_price(canvas, shown, color, 9, glow=0.9 if dark else 0.35, zone=zone, zone_color=MINT if entered else (150, 170, 190), marks=entered)
    if stage >= 0.45:
        note = notification(raw)
        note = note.resize((round(note.width * 0.95), round(note.height * 0.95)), Image.LANCZOS)
        canvas.alpha_composite(note, (round(low[0] - note.width * 0.55), round(HH * 0.03)))
    if stage >= 0.6:
        widget = glass_widget(dark)
        C.shadowed(canvas, widget, round(HW * 0.555), round(HH * 0.6), blur=40, offset=20, opacity=90)
    if stage >= 0.75:
        # The phone stands in the right third, whole down to its Home screen's cards, its bottom running off the frame.
        p = phone(site, round(HH * 0.98))
        px, py = round(HW * 0.79), round(HH * 0.2)
        C.shadowed(canvas, p, px, py, blur=50, offset=30, opacity=120)
        if stage >= 0.9:
            owl = C.owl_image(raw, "look-down-left", round(HH * 0.17))
            canvas.alpha_composite(owl, (round(px + p.width * 0.66 - owl.width / 2), round(py - owl.height * 0.93)))
    return canvas


def icon_on(world, site, size=1200):
    canvas = world(size, size)
    icon = Image.open(site / "icon-512.png").convert("RGBA").resize((560, 560), Image.LANCZOS)
    mask = Image.new("L", icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 559, 559), radius=126, fill=255)
    icon.putalpha(mask)
    C.shadowed(canvas, icon, (size - 560) // 2, (size - 560) // 2 - 30, blur=50, offset=30, opacity=120)
    return canvas


def rounded(img, w, h, radius=28):
    tile = img.convert("RGB").resize((w, h), Image.LANCZOS)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, h), radius=radius, fill=255)
    return tile, mask


def board(number, title, doc, frame, icon, bare):
    gap, hh = 30, 1000
    hw = round(HW * hh / HH)
    iw = hh
    sheet = Image.new("RGB", (hw + iw + 3 * gap, 170 + hh + gap + 420 + gap), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    d.text((gap, 30), f"{number} · {title}", font=C.font(C.ROUNDED, 66, "Heavy"), fill=(0, 0, 0))
    words = " ".join(doc.split())
    d.text((gap, 112), words if len(words) < 200 else words[:197] + "…", font=C.font(C.ROUNDED, 28, "Medium"), fill=(90, 90, 100))
    t, m = rounded(frame, hw, hh)
    sheet.paste(t, (gap, 170), m)
    t, m = rounded(icon, iw, hh)
    sheet.paste(t, (2 * gap + hw, 170), m)
    bw = round(HW * 420 / HH)
    t, m = rounded(bare, bw, 420)
    sheet.paste(t, (gap, 170 + hh + gap), m)
    d.text((gap * 2 + bw, 170 + hh + gap + 20), "The world alone: the video's first second, before the line starts drawing.",
           font=C.font(C.ROUNDED, 30, "Medium"), fill=(90, 90, 100))
    return sheet


def storyboard(world, dark, color, raw, site, out):
    stages = [(0.0, "0 s · the world"), (0.25, "2 s · the price line draws"), (0.4, "3 s · it dips into the zone"),
              (0.5, "4 s · the alert lands"), (0.8, "6 s · widget and iPhone rise"), (1.0, "8 s · Dippy lands")]
    fw, fh, gap = 1280, round(1280 * HH / HW), 24
    sheet = Image.new("RGB", (2 * fw + 3 * gap, 3 * (fh + 70) + gap), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for i, (stage, label) in enumerate(stages):
        x, y = gap + (i % 2) * (fw + gap), gap + (i // 2) * (fh + 70)
        t, m = rounded(header(world, dark, color, raw, site, stage), fw, fh, 18)
        sheet.paste(t, (x, y + 52), m)
        d.text((x, y + 6), label, font=C.font(C.ROUNDED, 34, "Bold"), fill=(0, 0, 0))
    sheet.save(out / "storyboard.png")


def render(raw, marketing, keys=None):
    out = marketing / "Concepts" / "HeaderWorlds"
    out.mkdir(parents=True, exist_ok=True)
    site = marketing.parent / "Website" / "assets"
    for number, (key, title, world, dark, color) in enumerate(WORLDS, 16):
        if keys and key not in keys:
            continue
        frame = header(world, dark, color, raw, site)
        frame.convert("RGB").save(out / f"{key}-header.png")
        bare = world(HW, HH)
        board(number, title, world.__doc__, frame, icon_on(world, site), bare).save(out / f"{key}.png")
        print("rendered", key, flush=True)
    boards = [Image.open(out / f"{k}.png") for k, *_ in WORLDS if (out / f"{k}.png").exists()]
    if boards:
        w = 1400
        thumbs = [b.resize((w, round(b.height * w / b.width)), Image.LANCZOS) for b in boards]
        sheet = Image.new("RGB", (2 * w + 60, sum(t.height for t in thumbs[::2]) + 40 * len(thumbs)), (242, 242, 247))
        y = 20
        for i in range(0, len(thumbs), 2):
            row = thumbs[i:i + 2]
            for j, t in enumerate(row):
                sheet.paste(t, (20 + j * (w + 20), y))
            y += max(t.height for t in row) + 20
        sheet.crop((0, 0, sheet.width, y)).save(out / "overview.png")
    key, title, world, dark, color = WORLDS[1]
    storyboard(world, dark, color, raw, site, out)


if __name__ == "__main__":
    render(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:] or None)
