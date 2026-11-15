"""Six app icon directions that sit between the header's day and night and still say "stocks" at a glance.

Every icon uses the same neutral sky, the header's teal twilight, so it belongs next to both the teal day and the navy
night of the screenshots, and the app's mint for the chart, the one color that already means "your price" in the app.

Run:  python3 Marketing/ScreenshotStudio/icon_concepts.py Marketing/ScreenshotStudio/Raw Marketing/Concepts/Icons
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C

S = 1024
MINT = (47, 230, 160)
CREAM = (255, 240, 205)
# The header's teal twilight: lighter than its night, deeper than its day.
TWILIGHT = [(0, (14, 50, 78)), (0.55, (22, 82, 108)), (1, (36, 112, 130))]
FIRS = (10, 36, 52)


def base(stops=TWILIGHT):
    return C.vertical_gradient((S, S), stops)


def owl(raw, pose, height):
    return C.owl_image(raw, pose, height)


def smooth(points, samples=24):
    """A Catmull-Rom curve through the points."""
    out = []
    pts = [points[0]] + points + [points[-1]]
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        for k in range(samples):
            t = k / samples
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in range(2)))
    out.append(points[-1])
    return out


def chart(canvas, points, width=44, color=MINT, glow=True, dot=True):
    """The app's line: a soft glow, the line, and the live dot at its end."""
    curve = smooth(points)
    k = 4
    big = Image.new("L", (S * k, S * k), 0)
    ImageDraw.Draw(big).line([(x * k, y * k) for x, y in curve], fill=255, width=width * k, joint="curve")
    for x, y in (curve[0], curve[-1]):
        r = width * k / 2
        ImageDraw.Draw(big).ellipse((x * k - r, y * k - r, x * k + r, y * k + r), fill=255)
    mask = big.resize((S, S), Image.LANCZOS)
    if glow:
        halo = Image.new("RGBA", (S, S), (*color, 0))
        halo.putalpha(mask.filter(ImageFilter.GaussianBlur(width * 0.9)).point(lambda a: round(a * 0.55)))
        canvas.alpha_composite(halo)
    line = Image.new("RGBA", (S, S), (*color, 255))
    line.putalpha(mask)
    canvas.alpha_composite(line)
    if dot:
        x, y = curve[-1]
        ring = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(ring)
        d.ellipse((x - width * 1.25, y - width * 1.25, x + width * 1.25, y + width * 1.25), fill=(*color, 90))
        d.ellipse((x - width * 0.62, y - width * 0.62, x + width * 0.62, y + width * 0.62), fill=(255, 255, 255, 255))
        canvas.alpha_composite(ring.filter(ImageFilter.GaussianBlur(1)))
    return curve


def firs(canvas, base_y, heights, seed, color=FIRS, gap=None):
    """A row of the header's firs along the bottom."""
    import random
    rng = random.Random(seed)
    layer = Image.new("L", (S * 2, S * 2), 0)
    d = ImageDraw.Draw(layer)
    x = -40
    while x < S + 60:
        h = rng.uniform(*heights)
        if not gap or abs(x - gap[0]) > gap[1]:
            w = h * 0.5
            for tier in range(3):
                top = base_y - h + tier * h * 0.22
                bottom = base_y - h * (0.45 - tier * 0.2) if tier < 2 else base_y
                spread = w * (0.55 + tier * 0.22)
                d.polygon([(x * 2, top * 2), ((x + spread) * 2, bottom * 2), ((x - spread) * 2, bottom * 2)], fill=255)
        x += rng.uniform(60, 120)
    mask = layer.resize((S, S), Image.LANCZOS)
    fill = Image.new("RGBA", (S, S), (*color, 255))
    fill.putalpha(mask)
    canvas.alpha_composite(fill)


def moon(canvas, x, y, r):
    reach = 2.4 if r < 120 else 1.25
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((x - r * reach, y - r * reach, x + r * reach, y + r * reach), fill=(255, 236, 190, 90 if r < 120 else 60))
    canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(min(r, 60))))
    C.full_moon(canvas, x, y, r)


# --- The directions ------------------------------------------------------------------------------------------------

def face(raw):
    """1 · Dippy's face fills the icon; the mint line of a dip and its recovery runs across his chest."""
    canvas = base()
    body = owl(raw, "idle", 1180)
    canvas.alpha_composite(body, (round(S / 2 - body.width / 2), 40))
    chart(canvas, [(60, 740), (230, 800), (400, 900), (580, 860), (760, 740), (930, 600)], width=40)
    return canvas


def perched(raw):
    """2 · Today's icon, in the header's world: Dippy sits in the bottom of the dip, firs and twilight behind him."""
    canvas = base()
    moon(canvas, 220, 200, 62)
    firs(canvas, S + 20, (260, 420), 4, color=(18, 60, 80))
    firs(canvas, S + 60, (300, 520), 9)
    curve = chart(canvas, [(-20, 380), (150, 560), (300, 760), (512, 820), (700, 700), (860, 360), (930, 250)], width=46)
    sitter = owl(raw, "idle", 520)
    canvas.alpha_composite(sitter, (round(512 - sitter.width / 2), round(842 - sitter.height)))
    return canvas


def treeline(raw):
    """3 · The forest is the chart: the treetops climb like a stock, the mint line traces them, the moon is the alert."""
    canvas = base()
    tops = [(60, 640), (190, 700), (320, 790), (450, 720), (580, 600), (710, 470), (840, 330)]
    layer = Image.new("L", (S * 2, S * 2), 0)
    d = ImageDraw.Draw(layer)
    for x, y in tops:
        h = S + 40 - y
        for tier in range(3):
            top = y + tier * h * 0.18
            bottom = y + h * (0.42 + tier * 0.29)
            spread = 64 + tier * 26
            d.polygon([(x * 2, top * 2), ((x + spread) * 2, bottom * 2), ((x - spread) * 2, bottom * 2)], fill=255)
    fill = Image.new("RGBA", (S, S), (*FIRS, 255))
    fill.putalpha(layer.resize((S, S), Image.LANCZOS))
    canvas.alpha_composite(fill)
    chart(canvas, [(60, 600), (190, 660), (320, 750), (450, 680), (580, 560), (710, 430), (840, 290)], width=34, dot=False)
    moon(canvas, 840, 230, 70)
    peek = owl(raw, "look-up", 440)
    canvas.alpha_composite(peek, (round(330 - peek.width / 2), round(S - peek.height * 0.62)))
    return canvas


def moonline(raw):
    """4 · A big moon, a mint dip running across it, and Dippy perched on the line in front: one bold silhouette."""
    canvas = base()
    moon(canvas, 512, 470, 300)
    chart(canvas, [(-30, 520), (180, 620), (380, 760), (560, 700), (760, 480), (950, 330)], width=46)
    sitter = owl(raw, "idle", 470)
    canvas.alpha_composite(sitter, (round(380 - sitter.width / 2), round(772 - sitter.height)))
    firs(canvas, S + 40, (180, 300), 6)
    return canvas


def eyes(raw):
    """5 · Eyes on the market: Dippy up close, a rising mint line shining in each eye."""
    canvas = base()
    body = owl(raw, "idle", 2300)
    canvas.alpha_composite(body, (round(S / 2 - body.width / 2), -140))
    # Find his eyes: the darkest round spots in the top half of the render, measured once for this pose and size.
    for cx in (200, 760):
        cy = 683
        r = 150
        lens = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        mask = Image.new("L", (S, S), 0)
        ImageDraw.Draw(mask).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
        tiny = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        chart(tiny, [(cx - r * 0.95, cy + r * 0.05), (cx - r * 0.45, cy + r * 0.4), (cx, cy + r * 0.15),
                     (cx + r * 0.4, cy - r * 0.2), (cx + r * 0.7, cy - r * 0.5)], width=22)
        lens.paste(tiny, (0, 0), Image.composite(tiny.getchannel("A"), Image.new("L", (S, S), 0), mask))
        canvas.alpha_composite(lens)
    return canvas


def candles(raw):
    """6 · Dippy perched on a candlestick chart: the market's own symbol, rising after one red dip, in the twilight."""
    canvas = base()
    moon(canvas, 230, 210, 58)
    d = ImageDraw.Draw(canvas)
    bars = [(150, 700, 830, True), (285, 630, 780, True), (420, 700, 900, False), (555, 600, 760, True), (690, 500, 680, True), (825, 420, 580, True)]
    for x, top, bottom, up in bars:
        color = MINT if up else (255, 96, 90)
        d.rounded_rectangle((x - 9, top - 70, x + 9, bottom + 70), radius=9, fill=(*color, 255))
        d.rounded_rectangle((x - 46, top, x + 46, bottom), radius=18, fill=(*color, 255))
    firs(canvas, S + 60, (200, 330), 6)
    sitter = owl(raw, "idle", 320)
    canvas.alpha_composite(sitter, (round(825 - sitter.width / 2), round(420 - 70 - sitter.height + 14)))
    return canvas


DIRECTIONS = [
    ("1 · Dippy's Face", face),
    ("2 · Perched on the Dip", perched),
    ("3 · The Forest Is the Chart", treeline),
    ("4 · Moon and Dip", moonline),
    ("5 · Eyes on the Market", eyes),
    ("6 · Candles", candles),
]


def rounded(image, size):
    image = image.resize((size, size), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4, size * 4), radius=size * 4 * 0.2237, fill=255)
    image.putalpha(mask.resize((size, size), Image.LANCZOS))
    return image


def board(out, made, day, night):
    """Every icon at App Store and Home Screen size, once on the teal day and once on the navy night."""
    width = 2600
    col = width // len(made)
    rows = []
    for background in (day, night):
        bg = background.convert("RGB").resize((width, round(width * background.height / background.width)), Image.LANCZOS)
        bg = bg.crop((0, (bg.height - 640) // 2, width, (bg.height - 640) // 2 + 640))
        for i, (label, image) in enumerate(made):
            cx = col * i + col // 2
            big = rounded(image, 300)
            bg.paste(big, (cx - 150, 70), big)
            small = rounded(image, 120)
            bg.paste(small, (cx - 60, 420), small)
        rows.append(bg)
    labels = Image.new("RGB", (width, 120), (242, 242, 247))
    d = ImageDraw.Draw(labels)
    for i, (label, _) in enumerate(made):
        d.text((col * i + col // 2, 36), label, font=C.font(C.ROUNDED, 34, "Bold"), fill=(0, 0, 0), anchor="ma")
    sheet = Image.new("RGB", (width, 640 * 2 + 120), (242, 242, 247))
    sheet.paste(rows[0], (0, 0))
    sheet.paste(rows[1], (0, 640))
    sheet.paste(labels, (0, 1280))
    sheet.save(out / "icons.png")


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    made = []
    for label, make in DIRECTIONS:
        image = make(raw).convert("RGB")
        image.save(out / f"{label.split(' · ')[0]}.png")
        made.append((label, image))
    store = Path(__file__).resolve().parent.parent / "AppStore"
    day = Image.open(store / "HeaderVideo/en/poster-day-night-3840x1646.png")
    # A clean stretch of the screenshots' night: their sky, stars and firs, without any headline.
    import random
    night = C.vertical_gradient((2600, 640), C.CYCLE_SKIES[2])
    d = ImageDraw.Draw(night)
    rng = random.Random(2)
    for _ in range(90):
        x, y, r = rng.uniform(0, 2600), rng.uniform(0, 420), rng.choice([2, 3, 4])
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, rng.randint(70, 180)))
    night.alpha_composite(C.forest((2600, 640), -10 ** 9, moon=False, drop=0.1, sky=False))
    board(out, made, day, night)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
