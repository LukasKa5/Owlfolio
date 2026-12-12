"""Ten "floating" App Store concepts, for iPhone, iPad, Mac and iPhone Duo. The app's pieces are the main players, on
their own and whole: a widget is the widget itself, not a photo of a Home Screen; the alert is the notification; the
odds are their card. Each piece is cut from today's app, sized to fit with room around it (nothing is ever cut off),
and set on Dippy's own color, Hero Scale's world without the chevrons.

Run:  python3 Marketing/ScreenshotStudio/store_floating.py Marketing/ScreenshotStudio/Raw Marketing
Writes Marketing/Concepts/Floating/<nn-key>/ (iPhone 1–3, iPad, Mac, Duo) and overview.png.
"""

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import compose as C
import creator_kit as K
import store_hero as S
import world_concepts as WC

NAVY, GREEN, MINT, AMBER = WC.NAVY, WC.GREEN, WC.MINT, WC.AMBER
BLUE = (92, 143, 242)
MARGIN = 56

PLATFORMS = {
    # size, headline top, headline size, where the pieces go (top, bottom)
    "iphone": ((1320, 2868), 200, 156, (800, 2790)),
    "ipad": ((2064, 2752), 190, 176, (760, 2680)),
    "mac": ((2880, 1800), 120, 132, (520, 1740)),
    "duo": ((2007, 2853), 210, 176, (820, 2780)),
}


# MARK: - The pieces, cut from today's app

class Pieces:
    def __init__(self, raw):
        self.raw = raw
        self.cache = {}

    def screen(self, name):
        return S.drop_leading_zero(Image.open(self.raw / "store-en" / f"{name}.png").convert("RGB"))

    def navy(self, name, box, radius=78):
        """A navy card or widget, found by its own edges inside `box`, so it's cut exactly where it ends."""
        image = self.screen(name).crop(box)
        return rounded(image.crop(card_bounds(image)), radius)

    def light(self, name, box, radius=78):
        return rounded(self.screen(name).crop(box), radius)

    def get(self, key):
        if key in self.cache:
            return self.cache[key]
        icon = Image.open(self.raw / "app-icon.png").convert("RGBA")
        notes = {
            "note-buy": ("NVDA entered your buy zone", "Now $211.38, inside $205–$217. Your plan: buy 3 shares."),
            "note-close": ("MSFT is close to your sell zone", "Now $543.45, just 8% away. Ready to take some profit?"),
            "note-brief": ("Your daily brief is ready", "Good morning! One minute with Dippy keeps your streak alive."),
        }
        if key in notes:
            piece = K.notification(icon, *notes[key], "now", scale=3)
            piece = piece.crop(piece.getbbox())
        elif key.startswith("widget-"):
            # Each widget rendered alone by the app (`-marketingScene widget-solo-…`), cut at its own edges.
            image = Image.open(self.raw / "store-en" / f"solo-{key.removeprefix('widget-')}.png").convert("RGB")
            # Alone on white, below the status bar and above the Home indicator: any row a fifth navy is the widget.
            piece = rounded(image.crop(card_bounds(image, share=0.2, top=180, bottom=2760)), 83)
        elif key == "notes-stack":
            cards = [self.get(k) for k in ("note-buy", "note-close", "note-brief")]
            gap = 36
            piece = Image.new("RGBA", (max(c.width for c in cards), sum(c.height for c in cards) + gap * 2), (0, 0, 0, 0))
            y = 0
            for card in cards:
                piece.alpha_composite(card, ((piece.width - card.width) // 2, y))
                y += card.height + gap
        elif key == "card-portfolio":
            piece = self.navy("home", (20, 340, 1300, 2330))
        elif key == "card-stock":
            piece = self.navy("stock", (20, 360, 1300, 1720))
        elif key == "card-odds":
            piece = self.navy("odds", (20, 380, 1300, 2340))
        elif key == "card-matchup":
            piece = self.navy("matchup", (20, 380, 1300, 1700))
        elif key == "card-crowd":
            piece = self.navy("flock", (20, 880, 1300, 1742))
        elif key == "card-fear":
            piece = self.navy("flock", (20, 1745, 1300, 2420))
        elif key == "card-income":
            piece = self.navy("income", (20, 400, 1300, 1030))
        elif key == "card-smart":
            piece = self.light("smart", (40, 392, 1280, 1068), 60)
        elif key == "watch":
            piece = Image.open(self.raw.parents[2] / "Website" / "assets" / "watch.webp").convert("RGBA")
        elif key == "mac":
            piece = Image.open(self.raw.parents[2] / "Website" / "assets" / "mac-home.webp").convert("RGBA")
        elif key == "duo":
            piece = Image.open(self.raw / "duo-tent-3d.png").convert("RGBA")
            piece = piece.crop(piece.getbbox())
        else:
            raise KeyError(key)
        self.cache[key] = piece
        return piece

    def owl(self, pose, height):
        return C.owl_image(self.raw, pose, height)


def card_bounds(image, threshold=80, share=0.5, top=0, bottom=None):
    """Where a card is: everything that isn't the screen's own background. The background's color is read at the
    screen's edge; a row belongs to the card when most of it differs from that, so the card's lighter tiles count and
    text around it never does. The card is the run of such rows around its middle."""
    a = np.asarray(image.convert("RGB")).astype(int)[top:bottom]
    canvas = a[:, :6].reshape(-1, 3).mean(axis=0)
    differs = np.abs(a - canvas).sum(axis=2) > 36
    frac = differs.mean(axis=1)
    rows = frac > share
    strong = np.where(rows)[0]
    middle = int(np.median(strong))
    y0 = middle
    while y0 > 0 and rows[y0 - 1]:
        y0 -= 1
    y1 = middle
    while y1 < len(rows) - 1 and rows[y1 + 1]:
        y1 += 1
    cols = np.where(differs[y0:y1 + 1].mean(axis=0) > 0.5)[0]
    return (int(cols.min()), y0 + top, int(cols.max()) + 1, y1 + 1 + top)


def rounded(image, radius):
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, image.width - 1, image.height - 1), radius=radius, fill=255)
    out = image.convert("RGBA")
    out.putalpha(mask)
    return out


# Each story: the headline, the main piece, and the pieces around it.
STORIES = {
    "iphone": [
        ("Track your\n*portfolio.*", "card-portfolio", ["widget-portfolio", "widget-nvda"]),
        ("I will\n*alert* you.", "notes-stack", ["watch"]),
        ("See the odds\n*before you buy.*", "card-odds", ["widget-nvda"]),
    ],
    "ipad": [("Right on your\n*Home Screen.*", "widget-plans", ["widget-portfolio", "widget-nvda"])],
    "mac": [("Your portfolio,\n*on your Mac.*", "mac", ["note-buy", "widget-nvda"])],
    "duo": [("Stand it up.\n*Watch the market.*", "duo", ["card-fear", "note-buy"])],
}


# MARK: - Drawing helpers

def background(size):
    w, h = size
    return WC.to_image(WC.grain(WC.gradient(w, h, [(0, (250, 252, 254)), (0.45, WC.BODY), (1, (228, 235, 243))]), 1.2)).convert("RGBA")


def headline(c, text, top, size):
    white, mint = C.WHITE, C.MINT
    C.WHITE, C.MINT = NAVY, GREEN
    try:
        C.title(c, 0, c.width, text, top, size)
    finally:
        C.WHITE, C.MINT = white, mint


def fit(image, max_w, max_h):
    k = min(max_w / image.width, max_h / image.height, 2.5)
    return image.resize((max(1, round(image.width * k)), max(1, round(image.height * k))), Image.LANCZOS)


def tilt(image, degrees):
    return image.rotate(degrees, resample=Image.BICUBIC, expand=True) if degrees else image


def put(c, image, cx, cy, blur=50, offset=34, opacity=100):
    """Centered on (cx, cy), but always whole: pushed back inside the canvas's margins."""
    x = min(max(cx - image.width / 2, MARGIN), c.width - MARGIN - image.width)
    y = min(max(cy - image.height / 2, MARGIN), c.height - MARGIN - image.height)
    C.shadowed(c, image, round(x), round(y), blur=blur, offset=offset, opacity=opacity)
    return x, y


def pill(text, color):
    f = C.font(C.ROUNDED, 54, "Bold")
    probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    w = round(probe.textlength(text, font=f)) + 64
    image = Image.new("RGBA", (w, 96), (0, 0, 0, 0))
    d = ImageDraw.Draw(image)
    d.rounded_rectangle((0, 0, w - 1, 95), radius=48, fill=(255, 255, 255, 255))
    d.text((w / 2, 48), text, font=f, fill=color, anchor="mm")
    return image


def sparkle(d, x, y, r, color):
    d.polygon([(x, y - r), (x + r * 0.28, y - r * 0.28), (x + r, y), (x + r * 0.28, y + r * 0.28),
               (x, y + r), (x - r * 0.28, y + r * 0.28), (x - r, y), (x - r * 0.28, y - r * 0.28)], fill=color)


def unit(c):
    return c.width / 1320 if c.width < c.height else c.height / 1800


# MARK: - The ten concepts. Each lays the pieces out in the area (top, bottom) of the canvas.

def depth_stack(c, area, p, main, extras):
    """1 · Depth Stack: the main piece sharp in front; the others behind it, smaller and softly out of focus."""
    top, bottom = area
    w, h = c.width, bottom - top
    for i, key in enumerate(extras):
        e = fit(p.get(key), w * 0.62, h * 0.42).filter(ImageFilter.GaussianBlur(3))
        put(c, tilt(e, [-6, 6][i % 2]), w * [0.3, 0.7][i % 2], top + h * (0.18 + 0.1 * i), opacity=60)
    m = fit(p.get(main), w * 0.86, h * 0.72)
    put(c, m, w / 2, top + h * 0.6, blur=70, offset=50, opacity=120)


def orbit(c, area, p, main, extras):
    """2 · Orbit: the main piece in the middle, the rest and little price chips circling it."""
    top, bottom = area
    w, h = c.width, bottom - top
    m = fit(p.get(main), w * 0.72, h * 0.58)
    put(c, m, w / 2, top + h * 0.5, blur=70, offset=46, opacity=120)
    spots = [(0.2, 0.1), (0.8, 0.9), (0.82, 0.08)]
    for (sx, sy), key in zip(spots, extras):
        e = fit(p.get(key), w * 0.42, h * 0.24)
        put(c, tilt(e, -5 if sx < 0.5 else 5), w * sx, top + h * sy)
    for (sx, sy), (text, color) in zip([(0.14, 0.86), (0.86, 0.5), (0.16, 0.46)], [("NVDA −5.7%", (210, 60, 60)), ("AAPL +1.0%", GREEN), ("VOO", NAVY)]):
        k = unit(c)
        chip = pill(text, color)
        chip = chip.resize((round(chip.width * k), round(chip.height * k)), Image.LANCZOS)
        put(c, tilt(chip, 6 if sx > 0.5 else -6), w * sx, top + h * sy, blur=30, offset=16, opacity=70)


def perched(c, area, p, main, extras):
    """3 · Perched: the main piece floating, tilted a little, with Dippy sitting on its top edge looking in."""
    top, bottom = area
    w, h = c.width, bottom - top
    m = tilt(fit(p.get(main), w * 0.84, h * 0.66), -3)
    x, y = put(c, m, w / 2, top + h * 0.5 + h * 0.06, blur=70, offset=46, opacity=120)
    o = p.owl("look-down-left", round(240 * unit(c)))
    c.alpha_composite(o, (round(x + m.width * 0.7 - o.width / 2), round(y - o.height * 0.86)))
    if extras:
        e = fit(p.get(extras[0]), w * 0.4, h * 0.2)
        put(c, tilt(e, 6), w * 0.78, bottom - e.height * 0.5)


def perspective(c, area, p, main, extras):
    """4 · Lifted: the main piece leaning back in 3D, with a long soft shadow under it, the others flat in front."""
    top, bottom = area
    w, h = c.width, bottom - top
    m = fit(p.get(main), w * 0.84, h * 0.6)
    mw, mh = m.size
    shrink = mw * 0.08
    coeffs = _perspective_coeffs([(shrink, 0), (mw - shrink, 0), (mw, mh), (0, mh)], [(0, 0), (mw, 0), (mw, mh), (0, mh)])
    # Lifted off the page rather than bent: a 3D lean cut its edges, and nothing may ever be cut.
    leaned = m
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse((w / 2 - mw * 0.42, h * 0.9 - 40, w / 2 + mw * 0.42, h * 0.9 + 40), fill=(20, 40, 70, 90))
    c.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(40)), (0, top))
    put(c, leaned, w / 2, top + h * 0.44, blur=40, offset=20, opacity=60)
    for i, key in enumerate(extras[:2]):
        e = fit(p.get(key), w * 0.44, h * 0.22)
        put(c, e, w * [0.28, 0.72][i], top + h * 0.86)


def _perspective_coeffs(src, dst):
    matrix = []
    for (x, y), (u, v) in zip(dst, src):
        matrix.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        matrix.append([0, 0, 0, x, y, 1, -v * x, -v * y])
    a = np.array(matrix, dtype=float)
    b = np.array(src).reshape(8)
    return np.linalg.solve(a, b).tolist()


def bento(c, area, p, main, extras):
    """5 · Bento: the pieces as a calm grid of floating tiles, the main one biggest, one tile cocked for fun."""
    top, bottom = area
    w, h = c.width, bottom - top
    m = fit(p.get(main), w * 0.88, h * 0.56)
    put(c, m, w / 2, top + m.height / 2 + 10, blur=60, offset=40, opacity=110)
    below = top + m.height + 60
    n = max(1, len(extras))
    for i, key in enumerate(extras):
        e = fit(p.get(key), (w - 2 * MARGIN) / n - 40, bottom - below - 20)
        put(c, tilt(e, 4 if i == n - 1 else 0), MARGIN + (w - 2 * MARGIN) * (i + 0.5) / n, below + (bottom - below) / 2)


def solo(c, area, p, main, extras):
    """6 · Solo: one piece, big and proud, a little tilted, with Dippy peeking out from behind it."""
    top, bottom = area
    w, h = c.width, bottom - top
    o = p.owl("look-up", round(300 * unit(c)))
    m = tilt(fit(p.get(main), w * 0.9, h * 0.8), 3)
    cx, cy = w / 2, top + h * 0.48
    c.alpha_composite(o, (round(cx - m.width * 0.42 - o.width * 0.2), round(cy + m.height * 0.5 - o.height * 0.55)))
    put(c, m, cx, cy, blur=70, offset=50, opacity=120)


def glass(c, area, p, main, extras):
    """7 · Glow: big soft blobs of the app's mint, blue and amber behind the pieces, like light under glass."""
    top, bottom = area
    w, h = c.width, bottom - top
    blobs = Image.new("RGBA", c.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(blobs)
    for cx, cy, r, color in [(0.25, 0.45, 0.32, MINT + (130,)), (0.78, 0.62, 0.3, BLUE + (110,)), (0.55, 0.9, 0.22, AMBER + (90,))]:
        R = r * min(w, c.height) * 1.3
        d.ellipse((w * cx - R, c.height * cy - R, w * cx + R, c.height * cy + R), fill=color)
    c.alpha_composite(blobs.filter(ImageFilter.GaussianBlur(min(w, c.height) * 0.08)))
    m = fit(p.get(main), w * 0.82, h * 0.6)
    put(c, m, w / 2, top + h * 0.45, blur=60, offset=40, opacity=90)
    for i, key in enumerate(extras[:2]):
        e = fit(p.get(key), w * 0.42, h * 0.2)
        put(c, e, w * [0.3, 0.7][i], top + h * 0.88, opacity=80)


def ribbon(c, area, p, main, extras):
    """8 · Ribbon: a mint price line weaves behind the pieces from edge to edge, dipping under the main one."""
    top, bottom = area
    w, h = c.width, bottom - top
    pts = [(x, top + h * 0.5 + h * 0.18 * math.sin(x / w * 5.2) + h * 0.12 * math.exp(-((x / w - 0.55) / 0.08) ** 2)) for x in range(0, w + 10, 10)]
    glow = Image.new("RGBA", c.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).line(pts, fill=MINT + (140,), width=round(60 * unit(c)), joint="curve")
    c.alpha_composite(glow.filter(ImageFilter.GaussianBlur(24 * unit(c))))
    ImageDraw.Draw(c).line(pts, fill=GREEN + (255,), width=round(16 * unit(c)), joint="curve")
    m = fit(p.get(main), w * 0.7, h * 0.56)
    put(c, m, w * 0.5, top + h * 0.42, blur=60, offset=40, opacity=110)
    for i, key in enumerate(extras[:2]):
        e = fit(p.get(key), w * 0.4, h * 0.2)
        put(c, tilt(e, [-4, 4][i]), w * [0.27, 0.73][i], top + h * 0.86)


def sparkles(c, area, p, main, extras):
    """9 · Sparkle: the main piece with little four-point stars and dots in the app's colors popping around it, and
    Dippy waving underneath, the way an app celebrates."""
    top, bottom = area
    w, h = c.width, bottom - top
    m = fit(p.get(main), w * 0.82, h * 0.6)
    x, y = put(c, m, w / 2, top + h * 0.42, blur=60, offset=40, opacity=110)
    d = ImageDraw.Draw(c)
    rng = random.Random(3)
    k = unit(c)
    for _ in range(14):
        sx = rng.choice([rng.uniform(MARGIN, x - 30), rng.uniform(x + m.width + 30, w - MARGIN)]) if x > 120 else rng.uniform(MARGIN, w - MARGIN)
        sy = rng.uniform(top, top + h * 0.8)
        if x - 20 < sx < x + m.width + 20 and y - 20 < sy < y + m.height + 20:
            continue
        sparkle(d, sx, sy, rng.uniform(14, 30) * k, rng.choice([AMBER, MINT, BLUE]))
    o = p.owl("wave", round(330 * k))
    c.alpha_composite(o, (round(w / 2 - o.width / 2), round(min(bottom - o.height, y + m.height + 30 * k))))
    if extras:
        e = fit(p.get(extras[0]), w * 0.34, h * 0.16)
        put(c, tilt(e, 6), w * 0.8, bottom - h * 0.08)


def cascade(c, area, p, main, extras):
    """10 · Cascade: the pieces tumbling down the image from top left to bottom right, each turned a little the
    other way, Dippy waiting at the end."""
    top, bottom = area
    w, h = c.width, bottom - top
    keys = [main] + extras
    n = len(keys)
    for i, key in enumerate(keys):
        size = 0.78 if i == 0 else 0.6
        e = fit(p.get(key), w * size, h / n * 1.05)
        put(c, tilt(e, [-4, 4, -3][i % 3]), w * (0.42 + 0.16 * (i / max(1, n - 1))), top + h * (i + 0.5) / n, opacity=100 if i == 0 else 85)
    o = p.owl("look-down-left", round(230 * unit(c)))
    c.alpha_composite(o, (round(MARGIN + 20), round(bottom - o.height)))


CONCEPTS = [
    ("01-depth-stack", "Depth Stack", depth_stack),
    ("02-orbit", "Orbit", orbit),
    ("03-perched", "Perched", perched),
    ("04-lifted", "Lifted", perspective),
    ("05-bento", "Bento", bento),
    ("06-solo", "Solo", solo),
    ("07-glow", "Glow", glass),
    ("08-ribbon", "Ribbon", ribbon),
    ("09-sparkle", "Sparkle", sparkles),
    ("10-cascade", "Cascade", cascade),
]


def render(raw, marketing):
    out = marketing / "Concepts" / "Floating"
    out.mkdir(parents=True, exist_ok=True)
    pieces = Pieces(raw)
    sheet_rows = []
    for key, title, layout in CONCEPTS:
        folder = out / key
        folder.mkdir(exist_ok=True)
        images = []
        for platform, stories in STORIES.items():
            size, top, hsize, area = PLATFORMS[platform]
            for n, (text, main, extras) in enumerate(stories, 1):
                c = background(size)
                headline(c, text, top, hsize)
                layout(c, area, pieces, main, extras)
                name = f"{platform}-{n}" if platform == "iphone" else platform
                c.convert("RGB").save(folder / f"{name}.png")
                images.append(c)
        sheet_rows.append((title, images))
        print("rendered", key, flush=True)
    overview(sheet_rows, out)


def overview(rows, out, h=520, gap=16):
    widths = [round(img.width * h / img.height) for img in rows[0][1]]
    width = sum(widths) + gap * (len(widths) + 1)
    sheet = Image.new("RGB", (width, len(rows) * (h + 90) + 20), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for r, (title, images) in enumerate(rows):
        y = 20 + r * (h + 90)
        d.text((gap, y), f"{r + 1} · {title}", font=C.font(C.ROUNDED, 40, "Heavy"), fill=(0, 0, 0))
        x = gap
        for img, w in zip(images, widths):
            tile = img.convert("RGB").resize((w, h), Image.LANCZOS)
            mask = Image.new("L", (w, h), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=16, fill=255)
            sheet.paste(tile, (x, y + 54), mask)
            x += w + gap
    sheet.save(out / "overview.png")


if __name__ == "__main__":
    render(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
