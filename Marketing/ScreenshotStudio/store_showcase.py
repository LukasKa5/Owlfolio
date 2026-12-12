"""Ten App Store showcase concepts: the app's own functions as the stars, big and whole, each picked for what makes
people pay (the buy zone and its alert, the odds, the portfolio, widgets, the Mac, iPhone Duo), with Dippy doing
something different in each. Pieces are the app's real components (cards cut at their edges, widgets rendered alone
by the app), on Dippy's own color, so every image matches the app and the App Store page.

Run:  python3 Marketing/ScreenshotStudio/store_showcase.py Marketing/ScreenshotStudio/Raw Marketing
Writes Marketing/Concepts/Showcase/<nn-key>/ (iphone-1..3, ipad, mac, duo) and overview.png.
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import store_floating as F

NAVY, GREEN, MINT, AMBER, BLUE = F.NAVY, F.GREEN, F.MINT, F.AMBER, F.BLUE

# headline, the star of the image, its accent
STORIES = {
    "iphone": [
        ("Never miss\n*the dip.*", "card-stock", "note-buy"),
        ("See the odds\n*before you buy.*", "card-odds", "widget-nvda"),
        ("Track your\n*portfolio.*", "card-portfolio", "widget-portfolio"),
    ],
    "ipad": [("Right on your\n*Home Screen.*", "widget-plans", "widget-portfolio")],
    "mac": [("Your portfolio,\n*on your Mac.*", "mac", "note-buy")],
    "duo": [("Stand it up.\n*Watch the market.*", "duo", "card-fear")],
}


def big(p, key, c, area, w=0.9, h=0.72):
    """The star, as big as the area allows."""
    top, bottom = area
    if c.width > c.height:
        # On a Mac canvas the window is the hero: almost the whole height, never a thumbnail.
        w, h = min(w, 0.9), max(h, 0.86)
    return F.fit(p.get(key), c.width * w, (bottom - top) * h)


# The Mac image gets its pieces area from just under the headline to the bottom edge.
MAC_AREA = (400, 1780)


def accent(p, key, c, w=0.62):
    piece = p.get(key)
    # Notifications are wide and thin; widgets are blocks: each gets the size that reads.
    share = 0.82 if key.startswith("note") else (0.42 if key == "widget-nvda" else w)
    return F.fit(piece, c.width * share, c.height * 0.24)


def owl(p, pose, c, height):
    return p.owl(pose, round(height * F.unit(c)))


def hug(c, area, p, main, extra):
    """1 · Hug: Dippy stands behind the star with his wings open around it, his face above its top edge."""
    top, bottom = area
    m = big(p, main, c, area, 0.84, 0.68)
    cy = top + (bottom - top) * 0.55
    if c.width > c.height:
        # No room above the window on a Mac: Dippy hugs its left side instead.
        cy = top + (bottom - top) * 0.5
        o = owl(p, "wings", c, 560)
        c.alpha_composite(o, (round(c.width / 2 - m.width / 2 - o.width * 0.55), round(cy - o.height * 0.3)))
    else:
        o = owl(p, "wings", c, 760)
        c.alpha_composite(o, (round(c.width / 2 - o.width / 2), round(cy - m.height / 2 - o.height * 0.42)))
    F.put(c, m, c.width / 2, cy, blur=70, offset=50, opacity=120)
    a = accent(p, extra, c)
    F.put(c, F.tilt(a, -4), c.width * 0.36, bottom - a.height * 0.45, blur=50, offset=30, opacity=110)


def peek(c, area, p, main, extra):
    """2 · Peek-a-boo: the star tilted, Dippy surprised, peeking out from behind its right edge."""
    top, bottom = area
    m = F.tilt(big(p, main, c, area, 0.86, 0.7), -5)
    cy = top + (bottom - top) * 0.5
    o = owl(p, "surprise", c, 520)
    x, y = (c.width - m.width) / 2 - c.width * 0.04, cy - m.height / 2
    c.alpha_composite(o, (round(x + m.width - o.width * 0.45), round(cy - o.height * 0.7)))
    F.put(c, m, c.width / 2 - c.width * 0.04, cy, blur=70, offset=50, opacity=120)
    a = accent(p, extra, c)
    F.put(c, F.tilt(a, 5), c.width * 0.6, top + a.height * 0.4, blur=50, offset=30, opacity=110)


def fan(c, area, p, main, extra):
    """3 · Fan: the star and its accent spread like two playing cards, Dippy winking from the top of the hand."""
    top, bottom = area
    wide = c.width > c.height
    a = F.tilt(F.fit(p.get(extra), c.width * (0.36 if wide else 0.6), (bottom - top) * 0.45), 9)
    if not wide:
        F.put(c, a, c.width * 0.68, top + (bottom - top) * 0.42, opacity=90)
    m = F.tilt(big(p, main, c, area, 0.8, 0.66), -4 if wide else -6)
    x, y = F.put(c, m, c.width * (0.46 if wide else 0.44), top + (bottom - top) * 0.56, blur=70, offset=50, opacity=120)
    if wide:
        # On the Mac the alert lands on top of the window's corner, so it's whole and clearly the newest thing.
        F.put(c, a, c.width * 0.78, bottom - a.height * 0.6, blur=50, offset=30, opacity=120)
    o = owl(p, "wink", c, 300)
    if c.width > c.height:
        c.alpha_composite(o, (round(x - o.width * 0.6), round(y + m.height - o.height * 0.9)))
    else:
        c.alpha_composite(o, (round(x + m.width * 0.12), round(y - o.height * 0.82)))


def chat(c, area, p, main, extra):
    """4 · Dippy Says: Dippy at the bottom, and what he tells you in a big speech bubble: the alert, the card."""
    top, bottom = area
    o = owl(p, "wave", c, 460)
    ox = F.MARGIN + 30
    c.alpha_composite(o, (round(ox), round(bottom - o.height)))
    m = big(p, main, c, (top, bottom - o.height * 0.55), 0.84, 0.8)
    bw, bh = m.width + 80, m.height + 80
    bubble = Image.new("RGBA", (bw, bh + 70), (0, 0, 0, 0))
    d = ImageDraw.Draw(bubble)
    d.rounded_rectangle((0, 0, bw - 1, bh - 1), radius=70, fill=(255, 255, 255, 255))
    d.polygon([(110, bh - 2), (200, bh - 2), (90, bh + 68)], fill=(255, 255, 255, 255))
    bubble.alpha_composite(m, (40, 40))
    F.put(c, bubble, c.width / 2 + 20, top + (bottom - top - o.height * 0.4) / 2, blur=50, offset=30, opacity=80)
    a = accent(p, extra, c, 0.5)
    F.put(c, F.tilt(a, 6), c.width - a.width / 2 - F.MARGIN - 20, bottom - a.height / 2 - 10, blur=40, offset=24, opacity=100)


def rain(c, area, p, main, extra):
    """5 · Alert Rain: the star in the middle and its alert landing again and again around it, at angles, while
    Dippy looks up at them."""
    top, bottom = area
    wide = c.width > c.height
    m = F.fit(p.get(main), c.width * 0.5, (bottom - top) * 0.8) if wide else big(p, main, c, area, 0.78, 0.6)
    cy = top + (bottom - top) * 0.52
    note = p.get("note-buy")
    # On the Mac the alerts land on both sides of the window instead of above and below it.
    drops = ([(0.16, 0.22, 0.26, -8), (0.85, 0.3, 0.24, 7), (0.14, 0.78, 0.24, 6), (0.86, 0.86, 0.26, -6)] if wide
             else [(0.24, 0.05, 0.5, -9), (0.8, 0.14, 0.42, 7), (0.18, 0.86, 0.4, 6), (0.84, 0.92, 0.46, -6)])
    for i, (sx, sy, s, r) in enumerate(drops):
        n = F.tilt(F.fit(note, c.width * s, c.height), r)
        F.put(c, n, c.width * sx, top + (bottom - top) * sy, blur=30, offset=20, opacity=70)
    F.put(c, m, c.width / 2, cy, blur=70, offset=50, opacity=120)
    o = owl(p, "look-up", c, 280)
    c.alpha_composite(o, (round(c.width / 2 - o.width / 2), round(bottom - o.height)))
    a = accent(p, extra, c)
    if not extra.startswith("note"):
        F.put(c, F.tilt(a, -5), c.width * 0.75, cy + m.height * 0.42, blur=50, offset=30, opacity=110)


def diagonal(c, area, p, main, extra):
    """6 · Navy Band: a wide band of the app's navy cuts across the image, the star sitting across it, Dippy flying
    over the top."""
    w, h = c.size
    band = Image.new("RGBA", c.size, (0, 0, 0, 0))
    ImageDraw.Draw(band).polygon([(0, h * 0.5), (w, h * 0.36), (w, h * 0.7), (0, h * 0.84)], fill=NAVY + (255,))
    c.alpha_composite(band)
    top, bottom = area
    m = F.tilt(big(p, main, c, area, 0.84, 0.66), 4)
    F.put(c, m, w / 2, top + (bottom - top) * 0.52, blur=70, offset=50, opacity=130)
    o = owl(p, "wings", c, 300)
    c.alpha_composite(o, (round(w * 0.08), round(top - o.height * 0.2)))
    a = accent(p, extra, c)
    F.put(c, F.tilt(a, -4), w * 0.64, bottom - a.height * 0.5, blur=50, offset=30, opacity=120)


def number(c, area, p, main, extra, value):
    """7 · Big Number: the one number that sells the feature, huge, in its own space next to the star."""
    top, bottom = area
    wide = c.width > c.height
    layer = Image.new("RGBA", c.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    f = C.font(C.ROUNDED, round((360 if wide else 420) * F.unit(c)), "Heavy")
    if wide:
        mid = (MAC_AREA[0] + MAC_AREA[1]) / 2
        m = F.fit(p.get(main), c.width * 0.62, (MAC_AREA[1] - MAC_AREA[0]) * 0.92)
        x, y = F.put(c, m, c.width * 0.62, mid, blur=70, offset=50, opacity=120)
        d.text((x / 2, mid - 60), value, font=f, fill=GREEN + (255,), anchor="mm")
        c.alpha_composite(layer)
        o = owl(p, "look-down-left", c, 260)
        c.alpha_composite(o, (round(x / 2 - o.width / 2), round(mid + f.size * 0.35)))
        return
    m = big(p, main, c, area, 0.84, 0.66)
    cy = bottom - m.height / 2 - (bottom - top) * 0.02
    d.text((c.width / 2, top + (cy - m.height / 2 - top) / 2), value, font=f, fill=GREEN + (255,), anchor="mm")
    c.alpha_composite(layer)
    F.put(c, m, c.width / 2, cy, blur=70, offset=50, opacity=120)
    o = owl(p, "look-down-left", c, 260)
    c.alpha_composite(o, (round(c.width - F.MARGIN - o.width), round(cy - m.height / 2 - o.height * 0.86)))


def sleepwatch(c, area, p, main, extra):
    """8 · While You Sleep: a soft night corner (the app's moon), Dippy asleep on the accent, and the star awake and
    glowing: he watches so you don't have to."""
    w, h = c.size
    glow = Image.new("RGBA", c.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((w * 0.55, -h * 0.1, w * 1.2, h * 0.32), fill=MINT + (60,))
    c.alpha_composite(glow.filter(ImageFilter.GaussianBlur(w * 0.08)))
    top, bottom = area
    m = big(p, main, c, area, 0.84, 0.64)
    F.put(c, m, w / 2, top + (bottom - top) * 0.44, blur=70, offset=50, opacity=120)
    a = accent(p, extra, c, 0.5)
    x, y = F.put(c, F.tilt(a, -3), w * 0.4, bottom - a.height * 0.55, blur=50, offset=30, opacity=110)
    o = owl(p, "sleep", c, 260)
    c.alpha_composite(o, (round(x + a.width * 0.6), round(y - o.height * 0.82)))


def lens(c, area, p, main, extra):
    """9 · Magnifier: Dippy holds a big round lens over the star, its most important part enlarged inside."""
    top, bottom = area
    m = big(p, main, c, area, 0.86, 0.72)
    cx, cy = c.width / 2, top + (bottom - top) * 0.5
    x, y = F.put(c, m, cx, cy, blur=70, offset=50, opacity=110)
    d = round(min(c.width, c.height) * 0.42)
    region = m.crop((m.width * 0.05, m.height * 0.05, m.width * 0.7, m.height * 0.05 + m.width * 0.65))
    region = region.resize((d, d), Image.LANCZOS)
    mask = Image.new("L", (d, d), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, d - 1, d - 1), fill=255)
    disc = Image.new("RGBA", (d + 40, d + 40), (0, 0, 0, 0))
    ImageDraw.Draw(disc).ellipse((0, 0, d + 39, d + 39), fill=(255, 255, 255, 255))
    ImageDraw.Draw(disc).ellipse((8, 8, d + 31, d + 31), fill=MINT + (255,))
    inner = Image.new("RGBA", (d, d), (0, 0, 0, 0))
    inner.paste(region, (0, 0), mask)
    disc.alpha_composite(inner, (20, 20))
    lx, ly = F.put(c, disc, c.width * 0.68, cy + m.height * 0.18, blur=50, offset=30, opacity=120)
    o = owl(p, "look-left", c, 300)
    c.alpha_composite(o, (round(min(c.width - o.width - F.MARGIN, lx + disc.width * 0.7)), round(ly + disc.height * 0.55)))


def podium(c, area, p, main, extra):
    """10 · Podium: the star stands on a soft white stage like a product on Apple's own pages, the accent leaning on
    it and Dippy presenting it from the side."""
    top, bottom = area
    w = c.width
    stage = Image.new("RGBA", c.size, (0, 0, 0, 0))
    sy = top + (bottom - top) * 0.86
    ImageDraw.Draw(stage).ellipse((w * 0.08, sy - 60 * F.unit(c), w * 0.92, sy + 60 * F.unit(c)), fill=(255, 255, 255, 220))
    c.alpha_composite(stage.filter(ImageFilter.GaussianBlur(10)))
    m = big(p, main, c, (top, sy), 0.82, 0.86)
    F.put(c, m, w / 2, sy - m.height / 2 - 10, blur=60, offset=36, opacity=110)
    a = accent(p, extra, c, 0.46)
    F.put(c, F.tilt(a, 8), w * 0.78, sy - a.height * 0.45, blur=40, offset=24, opacity=110)
    o = owl(p, "wave", c, 300)
    c.alpha_composite(o, (round(F.MARGIN + 10), round(sy - o.height + 20)))


NUMBERS = {"card-stock": "−6%", "card-odds": "65%", "card-portfolio": "+15%", "widget-plans": "4", "mac": "24/7", "duo": "59"}

CONCEPTS = [
    ("01-hug", "Hug", hug),
    ("02-peek", "Peek-a-boo", peek),
    ("03-fan", "Fan", fan),
    ("04-dippy-says", "Dippy Says", chat),
    ("05-alert-rain", "Alert Rain", rain),
    ("06-navy-band", "Navy Band", diagonal),
    ("07-big-number", "Big Number", lambda c, a, p, m, e: number(c, a, p, m, e, NUMBERS.get(m, ""))),
    ("08-while-you-sleep", "While You Sleep", sleepwatch),
    ("09-magnifier", "Magnifier", lens),
    ("10-podium", "Podium", podium),
]


def render(raw, marketing):
    out = marketing / "Concepts" / "Showcase"
    out.mkdir(parents=True, exist_ok=True)
    pieces = F.Pieces(raw)
    rows = []
    for key, title, layout in CONCEPTS:
        folder = out / key
        folder.mkdir(exist_ok=True)
        images = []
        for platform, stories in STORIES.items():
            size, top, hsize, area = F.PLATFORMS[platform]
            for n, (text, main, extra) in enumerate(stories, 1):
                c = F.background(size)
                F.headline(c, text, top, hsize)
                layout(c, MAC_AREA if platform == "mac" else area, pieces, main, extra)
                c.convert("RGB").save(folder / (f"{platform}-{n}.png" if platform == "iphone" else f"{platform}.png"))
                images.append(c)
        rows.append((title, images))
        print("rendered", key, flush=True)
    F.overview(rows, out)


if __name__ == "__main__":
    render(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
