"""Ten playful App Store sets in the spirit of the Stickers concept: the app's real pieces (cards, the alert, widgets,
the Watch) as big stickers, Dippy in a new pose on every image, and one picture that runs on across all five images,
so pieces, lines and Dippy himself cross from one image into the next. Every image in a set has its own layout.

The five stories are the ones that sell Pro: the dip alert, the odds, the portfolio, the crowd, widgets + Watch.

Run (from Marketing/ScreenshotStudio):  python3 store_stickers.py Raw ..
Writes Marketing/Concepts/Stickers/<nn-key>/01..05.png, a strip.png per set, and overview.png.
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import store_floating as F
import world_concepts as WC

W, H, N = 1320, 2868, 5
NAVY, GREEN, MINT, AMBER, BLUE = F.NAVY, F.GREEN, F.MINT, F.AMBER, F.BLUE
CORAL = (255, 107, 107)
NIGHT = (14, 30, 52)

HEADS = [
    "Never miss\n*the dip.*",
    "See the odds\n*before you buy.*",
    "Track your\n*portfolio.*",
    "See what\n*the crowd does.*",
    "Right on your\n*Home Screen.*",
]
TAGS = ["NVDA hit your zone", "65% chance", "+15.5% this year", "Live from the Flock", "Widgets + Watch"]


# MARK: - Drawing

def sticker(image, border=24):
    """A white die-cut edge around any shape, like a real sticker. Grown on a small copy so big cards stay fast."""
    pad = border + 4
    canvas = Image.new("RGBA", (image.width + pad * 2, image.height + pad * 2), (0, 0, 0, 0))
    canvas.alpha_composite(image, (pad, pad))
    k = 4
    small = canvas.getchannel("A").resize((canvas.width // k, canvas.height // k), Image.BILINEAR)
    small = small.point(lambda a: 255 if a > 40 else 0).filter(ImageFilter.MaxFilter((border // k) * 2 + 1))
    edge = small.resize(canvas.size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(1.2))
    white = Image.new("RGBA", canvas.size, (255, 255, 255, 255))
    white.putalpha(edge)
    white.alpha_composite(canvas)
    return white


def fit(image, w=None, h=None):
    k = min(w / image.width if w else 9, h / image.height if h else 9)
    return image.resize((round(image.width * k), round(image.height * k)), Image.LANCZOS)


class Strip:
    """Five images drawn as one wide picture, then cut apart. x is given per image (i, local x), and may run past
    0 or W: that's how things cross into the neighbouring image."""

    def __init__(self, p, background=None, border=24):
        self.p = p
        self.c = background if background is not None else F.background((W * N, H))
        self.border = border

    def head(self, i, text, top=200, size=156, dark=False):
        if dark:
            C.title(self.c, W * i, W, text, top, size)
        else:
            white, mint = C.WHITE, C.MINT
            C.WHITE, C.MINT = NAVY, GREEN
            try:
                C.title(self.c, W * i, W, text, top, size)
            finally:
                C.WHITE, C.MINT = white, mint

    def layer(self, image, i, x, y, rot=0, border=None, shadow=1.0, flip=False):
        if flip:
            image = image.transpose(Image.FLIP_LEFT_RIGHT)
        b = self.border if border is None else border
        if b:
            image = sticker(image, b)
        if rot:
            image = image.rotate(rot, resample=Image.BICUBIC, expand=True)
        left, top = W * i + x - image.width / 2, y - image.height / 2
        if shadow:
            C.shadowed(self.c, image, left, top, blur=46, offset=30, opacity=round(95 * shadow))
        else:
            C.paste_clipped(self.c, image, round(left), round(top))
        return left, top, image.width, image.height

    def piece(self, key, i, x, y, w=None, h=None, rot=0, **kw):
        return self.layer(fit(self.p.get(key), w, h), i, x, y, rot, **kw)

    def owl(self, pose, i, x, y, h, rot=0, **kw):
        return self.layer(self.p.owl(pose, h), i, x, y, rot, **kw)

    def pill(self, text, i, x, y, color=GREEN, rot=0, size=58, fill=(255, 255, 255), **kw):
        f = C.font(C.ROUNDED, size, "Heavy")
        probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
        w, h = round(probe.textlength(text, font=f)) + size * 1.4, round(size * 1.9)
        image = Image.new("RGBA", (round(w), h), (0, 0, 0, 0))
        d = ImageDraw.Draw(image)
        d.rounded_rectangle((0, 0, image.width - 1, h - 1), radius=h // 2, fill=fill + (255,))
        d.text((image.width / 2, h / 2), text, font=f, fill=color, anchor="mm")
        return self.layer(image, i, x, y, rot, **kw)

    def spark(self, i, x, y, r, color=AMBER):
        F.sparkle(ImageDraw.Draw(self.c), W * i + x, y, r, color)

    def draw(self):
        return ImageDraw.Draw(self.c)

    def images(self):
        return [self.c.crop((W * i, 0, W * (i + 1), H)) for i in range(N)]


def sparkles(s, spots):
    for i, x, y, r, color in spots:
        s.spark(i, x, y, r, color)


def smooth(points, steps=24):
    """Catmull-Rom through the points, for lines that flow across images."""
    out = []
    pts = [points[0]] + points + [points[-1]]
    for k in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[k - 1], pts[k], pts[k + 1], pts[k + 2]
        for t in [j / steps for j in range(steps)]:
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[a]) + (-p0[a] + p2[a]) * t + (2 * p0[a] - 5 * p1[a] + 4 * p2[a] - p3[a]) * t2
                                    + (-p0[a] + 3 * p1[a] - 3 * p2[a] + p3[a]) * t3) for a in (0, 1)))
    out.append(points[-1])
    return out


def g(i, x):
    """Global x for image i, local x."""
    return W * i + x


# MARK: - The ten sets

def sticker_bomb(p):
    """1 · Sticker Bomb: the liked Stickers concept, grown into a set. Every piece is a sticker slapped on at its own
    angle; Dippy stickers sit on the cuts between images, half in each, so the set reads as one sheet."""
    s = Strip(p)
    for i, t in enumerate(HEADS):
        s.head(i, t)
    # 1: the stock card big, the alert slapped across its foot.
    s.piece("card-stock", 0, 640, 1380, w=1080, rot=-5)
    s.piece("note-buy", 0, 680, 2250, w=1100, rot=4)
    s.pill("Buy zone!", 0, 1040, 760, GREEN, rot=9, size=64)
    # 2: the odds tall, the NVDA widget in the corner, Dippy waving on the cut.
    s.piece("card-odds", 1, 650, 1480, h=1650, rot=3)
    s.piece("widget-nvda", 1, 1060, 2470, w=440, rot=-9)
    s.owl("wave", 1, 0, 2620, 470, rot=8)
    # 3: the card high, the widget under it.
    s.piece("card-portfolio", 2, 660, 1420, h=1550, rot=-3)
    s.piece("widget-portfolio", 2, 700, 2480, w=820, rot=4)
    # 4: two stickers stacked loosely, Dippy winking on the next cut.
    s.piece("card-crowd", 3, 640, 1150, w=1120, rot=4)
    s.piece("card-fear", 3, 680, 1860, w=1000, rot=-4)
    s.owl("wink", 3, 0, 2630, 460, rot=-7)
    # 5: a little pile of widgets and the Watch.
    s.piece("widget-plans", 4, 640, 1250, w=960, rot=-4)
    s.piece("watch", 4, 520, 2180, h=800, rot=-10)
    s.piece("widget-nvda", 4, 1000, 2120, w=440, rot=7)
    s.owl("surprise", 4, 960, 2660, 320, rot=10)
    sparkles(s, [(0, 160, 700, 26, AMBER), (1, 140, 780, 20, BLUE), (2, 1180, 2700, 28, AMBER), (3, 160, 2300, 22, MINT),
                 (4, 1150, 1700, 26, AMBER), (2, 160, 2700, 18, BLUE), (3, 1200, 760, 24, AMBER)])
    return s


def price_ride(p):
    """2 · Price Line Ride: one green price line runs through all five images. It dips into the buy zone in the first,
    where the alert fires; Dippy rides it like a slide from one image into the next; every card is pinned on it."""
    s = Strip(p, border=20)
    for i, t in enumerate(HEADS):
        s.head(i, t)
    pts = [(-40, 1250), (g(0, 400), 1700), (g(0, 900), 2420), (g(1, 250), 1650), (g(1, 900), 1250), (g(2, 300), 1550),
           (g(2, 1000), 1100), (g(3, 400), 1650), (g(3, 1000), 1350), (g(4, 500), 1500), (g(4, 1400), 900)]
    line = smooth(pts)
    d = s.draw()
    band = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
    ImageDraw.Draw(band).rectangle((0, 2280, g(1, 200), 2560), fill=MINT + (70,))
    s.c.alpha_composite(band)
    s.draw().text((g(0, 70), 2300), "Your buy zone", font=C.font(C.ROUNDED, 50, "Bold"), fill=GREEN)
    glow = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).line(line, fill=MINT + (140,), width=80, joint="curve")
    s.c.alpha_composite(glow.filter(ImageFilter.GaussianBlur(30)))
    d = s.draw()
    d.line(line, fill=GREEN, width=26, joint="curve")
    # Cards pinned on the line, each image laid out differently.
    s.piece("card-stock", 0, 640, 1150, w=900, rot=-4)
    s.piece("note-buy", 0, 560, 2650, w=1000, rot=-3)  # the alert, right where the line hits the zone
    s.piece("card-odds", 1, 760, 1500, h=1500, rot=4)
    s.piece("card-portfolio", 2, 640, 2050, h=1350, rot=-3)
    s.piece("widget-portfolio", 2, 820, 860, w=820, rot=5)
    s.piece("card-crowd", 3, 600, 2100, w=1100, rot=3)
    s.piece("card-fear", 3, 720, 920, w=900, rot=-4)
    s.piece("widget-plans", 4, 540, 2150, w=900, rot=-3)
    s.piece("watch", 4, 960, 1130, h=620, rot=10)
    # Dippy rides the line at the bottom of the dip, and again at the end, looking ahead.
    s.owl("wings", 0, 920, 2230, 380, rot=-18, border=16)
    s.owl("look-up", 3, 1320, 1180, 330, rot=6, border=16)
    for i, x, y in [(0, 900, 2420), (2, 1000, 1100)]:
        d.ellipse((g(i, x) - 34, y - 34, g(i, x) + 34, y + 34), fill=(255, 255, 255), outline=GREEN, width=12)
    return s


def flight_path(p):
    """3 · Flight Path: a dashed flight path loops through the set and Dippy flies along it, a new pose in every image,
    dropping each feature off as he passes. The loops cross the cuts."""
    s = Strip(p, border=0)
    for i, t in enumerate(HEADS):
        s.head(i, t)
    pts = [(g(0, 120), 2700), (g(0, 300), 2000), (g(0, 1150), 2560), (g(1, 300), 2650), (g(1, 1100), 700),
           (g(2, 120), 760), (g(2, 300), 2700), (g(3, 100), 2600), (g(3, 1250), 720), (g(4, 200), 720), (g(4, 1150), 2650)]
    path = smooth(pts, 40)
    d = s.draw()
    acc = 0
    for a, b in zip(path, path[1:]):
        seg = math.dist(a, b)
        if int(acc / 46) % 2 == 0:
            d.line([a, b], fill=GREEN + (190,), width=18)
        acc += seg
    s.piece("card-stock", 0, 660, 1300, w=1120, rot=-3)
    s.piece("note-buy", 0, 640, 2160, w=1140, rot=3)
    s.piece("card-odds", 1, 620, 1720, h=1950, rot=0)
    s.piece("widget-portfolio", 2, 640, 830, w=1000, rot=0)
    s.piece("card-portfolio", 2, 680, 1980, h=1450, rot=0)
    s.piece("card-crowd", 3, 640, 1280, w=1160)
    s.piece("card-fear", 3, 640, 2000, w=1160)
    s.piece("widget-plans", 4, 650, 1380, w=1060)
    s.piece("watch", 4, 680, 2330, h=700, rot=8)
    s.piece("widget-nvda", 4, 280, 2330, w=420, rot=-6)
    # Dippy along his path.
    s.owl("wings", 0, 1240, 2640, 360, rot=-12, shadow=0.6)
    s.owl("look-down-left", 1, 1180, 720, 330, rot=10, shadow=0.6)
    s.owl("surprise", 2, 1320, 2700, 300, rot=-8, shadow=0.6)
    s.owl("wave", 3, 120, 2650, 360, rot=8, shadow=0.6)
    s.owl("wink", 4, 1060, 2620, 330, rot=-6, shadow=0.6)
    return s


def navy_wave(p):
    """4 · Navy Wave: the app's navy rolls through the set as one big wave; the cards surf it, half in the light,
    half in the dark, and Dippy dives through a crest between two images."""
    s = Strip(p, border=0)
    wave = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
    top = [(x, 1650 + 380 * math.sin(x / 900 + 0.6) + 120 * math.sin(x / 330)) for x in range(0, W * N + 20, 20)]
    ImageDraw.Draw(wave).polygon(top + [(W * N, H), (0, H)], fill=NAVY + (255,))
    s.c.alpha_composite(wave)
    crest = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
    ImageDraw.Draw(crest).line(top, fill=MINT + (200,), width=14)
    s.c.alpha_composite(crest)
    for i, t in enumerate(HEADS):
        s.head(i, t)
    s.piece("card-stock", 0, 640, 1500, w=1100, rot=-4, shadow=1.4)
    s.piece("note-buy", 0, 600, 2480, w=1000, rot=3, shadow=1.4)
    s.piece("card-odds", 1, 700, 1650, h=1860, rot=4, shadow=1.4)
    s.piece("card-portfolio", 2, 640, 1650, h=1800, rot=-4, shadow=1.4)
    s.piece("card-fear", 3, 660, 900, w=1000, rot=4, shadow=1.4)
    s.piece("card-crowd", 3, 640, 1650, w=1180, rot=-3, shadow=1.4)
    s.piece("widget-plans", 4, 640, 1350, w=1040, rot=3, shadow=1.4)
    s.piece("watch", 4, 560, 2330, h=780, rot=-6, shadow=1.4)
    s.owl("wings", 1, 0, 2600, 440, rot=-14)
    s.owl("look-up", 3, 220, 2560, 380, rot=0)
    s.owl("wink", 4, 1080, 2560, 420, rot=0)
    return s


def night_to_day(p):
    """5 · Night to Day: the set starts at night, under the app's moon, where the alert finds you while you sleep, and
    the sky brightens image by image into a clear day. Dippy sleeps in the first image and is wide awake by the end."""
    sky = WC.gradient(W * N, H, [(0, NIGHT)])
    base = Image.new("RGB", (W * N, 1))
    stops = [(0, NIGHT), (0.22, (24, 48, 82)), (0.42, (120, 150, 190)), (0.6, (226, 236, 246)), (1, (248, 251, 254))]
    for x in range(W * N):
        t = x / (W * N - 1)
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if a <= t <= b:
                k = (t - a) / (b - a)
                base.putpixel((x, 0), tuple(round(ca[j] + (cb[j] - ca[j]) * k) for j in range(3)))
                break
    bg = base.resize((W * N, H)).convert("RGBA")
    d = ImageDraw.Draw(bg)
    rng = random.Random(3)
    for _ in range(140):
        x, y = rng.uniform(0, W * 2.1), rng.uniform(0, H)
        r = rng.choice([3, 4, 5, 7])
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, round(200 * (1 - x / (W * 2.2)))))
    moon = Image.new("RGBA", (420, 420), (0, 0, 0, 0))
    ImageDraw.Draw(moon).ellipse((0, 0, 419, 419), fill=(250, 244, 214, 255))
    ImageDraw.Draw(moon).ellipse((120, -40, 520, 360), fill=(0, 0, 0, 0))
    bg.alpha_composite(moon, (g(0, 960), 610))
    sun = Image.new("RGBA", (900, 900), (0, 0, 0, 0))
    ImageDraw.Draw(sun).ellipse((200, 200, 700, 700), fill=(255, 214, 120, 255))
    bg.alpha_composite(sun.filter(ImageFilter.GaussianBlur(60)), (g(4, 700), 300))
    s = Strip(p, bg, border=20)
    for i, t in enumerate(HEADS):
        s.head(i, t, dark=i < 2)
    s.owl("sleep", 0, 400, 2480, 520)
    s.piece("note-buy", 0, 660, 1100, w=1180, rot=-3)
    s.piece("card-stock", 0, 760, 1760, w=880, rot=4)
    s.piece("card-odds", 1, 640, 1700, h=1950, rot=-3)
    s.owl("look-up", 1, 1320, 2620, 360)
    s.piece("card-portfolio", 2, 700, 1720, h=1820, rot=3)
    s.piece("card-crowd", 3, 640, 1200, w=1150, rot=-3)
    s.piece("card-fear", 3, 700, 1900, w=1050, rot=3)
    s.owl("wave", 3, 1320, 2560, 440)
    s.piece("widget-plans", 4, 620, 1450, w=1060, rot=-3)
    s.piece("watch", 4, 380, 2380, h=700, rot=-8)
    s.owl("wings", 4, 950, 2520, 480)
    return s


def scrapbook(p):
    """6 · Scrapbook: the pieces taped in like a scrapbook, with mint tape strips, hand-drawn arrows that run from one
    image into the next, and handwritten-style notes pointing at what matters."""
    s = Strip(p, border=18)
    for i, t in enumerate(HEADS):
        s.head(i, t)

    def tape(i, x, y, rot, w=300):
        t = Image.new("RGBA", (w, 90), MINT + (150,))
        s.layer(t, i, x, y, rot, border=0, shadow=0.2)

    def arrow(points, color=NAVY):
        line = smooth(points, 30)
        d = s.draw()
        d.line(line, fill=color + (210,), width=12, joint="curve")
        (x0, y0), (x1, y1) = line[-4], line[-1]
        a = math.atan2(y1 - y0, x1 - x0)
        for da in (2.5, -2.5):
            d.line([(x1, y1), (x1 + 60 * math.cos(a + da), y1 + 60 * math.sin(a + da))], fill=color + (210,), width=12)

    def note(i, x, y, text, rot, color=NAVY):
        f = C.font(C.ROUNDED, 64, "Bold")
        img = Image.new("RGBA", (900, 120), (0, 0, 0, 0))
        ImageDraw.Draw(img).text((450, 60), text, font=f, fill=color, anchor="mm")
        img = img.crop(img.getbbox())
        s.layer(img, i, x, y, rot, border=0, shadow=0)

    s.piece("card-stock", 0, 620, 1350, w=1040, rot=-4)
    tape(0, 300, 720, -30)
    tape(0, 1000, 760, 28)
    s.piece("note-buy", 0, 700, 2250, w=1100, rot=3)
    tape(0, 700, 2010, 2, 260)
    note(0, 400, 2640, "this is when you buy!", -4, GREEN)
    s.piece("card-odds", 1, 680, 1680, h=1800, rot=3)
    tape(1, 680, 790, -4, 360)
    note(1, 640, 2730, "odds, not guesses", 2, GREEN)
    s.piece("card-portfolio", 2, 640, 1760, h=1700, rot=-3)
    tape(2, 240, 920, -35)
    s.piece("card-crowd", 3, 600, 1150, w=1080, rot=4)
    tape(3, 600, 760, 3, 320)
    s.piece("card-fear", 3, 720, 1900, w=1000, rot=-5)
    note(3, 660, 2400, "what everyone's doing", -3, GREEN)
    s.piece("widget-plans", 4, 600, 1300, w=980, rot=-4)
    tape(4, 600, 710, 4, 300)
    s.piece("watch", 4, 900, 2250, h=820, rot=9)
    tape(4, 900, 1820, -8, 220)
    arrow([(g(0, 1150), 2540), (g(0, 1340), 2420), (g(1, 120), 2620)])
    arrow([(g(1, 1180), 2500), (g(1, 1300), 2350), (g(2, 120), 2200)])
    arrow([(g(3, 1150), 2600), (g(3, 1310), 2480), (g(4, 140), 2600)])
    s.owl("look-down-left", 2, 1150, 2660, 300)
    s.owl("wink", 3, 1100, 2640, 300)
    s.owl("wave", 4, 350, 2400, 420)
    return s


def dippy_says(p):
    """7 · Dippy Says: Dippy talks you through the set. His speech bubbles hold the app's pieces, and the "…" of each
    bubble trails across the cut into the next image, like one conversation."""
    s = Strip(p, border=0)
    for i, t in enumerate(HEADS):
        s.head(i, t)

    def bubble(i, keys, cx, cy, w, tail):
        items = [fit(p.get(k), w - 120, None) for k in keys]
        bh = sum(it.height for it in items) + 60 * (len(items) + 1)
        b = Image.new("RGBA", (w, bh + 90), (0, 0, 0, 0))
        d = ImageDraw.Draw(b)
        d.rounded_rectangle((0, 0, w - 1, bh - 1), radius=90, fill=(255, 255, 255, 255))
        tx = w * tail
        d.polygon([(tx - 60, bh - 4), (tx + 60, bh - 4), (tx - 30 if tail < 0.5 else tx + 30, bh + 88)], fill=(255, 255, 255, 255))
        y = 60
        for it in items:
            b.alpha_composite(it, (round((w - it.width) / 2), y))
            y += it.height + 60
        return s.layer(b, i, cx, cy, 0, border=0, shadow=0.9)

    def dots(i, x, y):
        d = s.draw()
        for k, r in enumerate([26, 34, 42]):
            cx = g(i, x) + k * 110
            d.ellipse((cx - r, y - r, cx + r, y + r), fill=(255, 255, 255))

    bubble(0, ["note-buy", "card-stock"], 660, 1500, 1220, 0.25)
    s.owl("wave", 0, 300, 2600, 420)
    dots(0, 1180, 2500)
    bubble(1, ["card-odds"], 660, 1560, 1100, 0.8)
    s.owl("look-down-left", 1, 1080, 2660, 300)
    bubble(2, ["widget-portfolio", "card-portfolio"], 660, 1630, 1030, 0.2)
    s.owl("wink", 2, 230, 2700, 280)
    dots(2, 1180, 2560)
    bubble(3, ["card-crowd", "card-fear"], 660, 1480, 1200, 0.75)
    s.owl("surprise", 3, 1020, 2600, 400)
    bubble(4, ["widget-plans"], 620, 1300, 1080, 0.3)
    s.owl("wings", 4, 400, 2520, 560)
    s.piece("watch", 4, 1020, 2300, h=780, rot=8, border=20)
    return s


def color_blobs(p):
    """8 · Color Pop: big soft circles in Dippy's colours (mint, amber, blue, coral) sit on the cuts between images,
    tying the set together; the stickers pop on top of them."""
    s = Strip(p, border=24)
    d = ImageDraw.Draw(s.c)
    for i, x, y, r, col in [(1, 0, 1300, 620, MINT), (2, 0, 2300, 560, (255, 214, 120)), (3, 0, 1100, 600, (176, 202, 250)),
                            (4, 0, 2200, 540, (255, 180, 180)), (0, 300, 2500, 380, (176, 202, 250)),
                            (4, 1200, 900, 420, MINT)]:
        blob = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
        ImageDraw.Draw(blob).ellipse((g(i, x) - r, y - r, g(i, x) + r, y + r), fill=col + (150,))
        s.c.alpha_composite(blob)
    for i, t in enumerate(HEADS):
        s.head(i, t)
    s.piece("card-stock", 0, 640, 1320, w=1020, rot=4)
    s.piece("note-buy", 0, 680, 2160, w=1100, rot=-4)
    s.piece("card-odds", 1, 720, 1300, h=1300, rot=-4)
    s.pill("65% chance", 1, 760, 2600, GREEN, rot=4, size=70)
    s.piece("card-portfolio", 2, 640, 1630, h=1620, rot=3)
    s.pill("+15.5%", 2, 340, 2640, GREEN, rot=-8, size=90)
    s.piece("card-crowd", 3, 700, 1500, w=1140, rot=-3)
    s.piece("card-fear", 3, 720, 2300, w=900, rot=5)
    s.piece("widget-plans", 4, 680, 1430, w=1040, rot=3)
    s.piece("widget-nvda", 4, 1000, 2400, w=470, rot=-8)
    s.owl("wink", 0, 260, 2640, 360, rot=-6)
    s.owl("surprise", 2, 1320, 2620, 380, rot=6)
    s.owl("wave", 4, 360, 2480, 520, rot=6)
    return s


def ribbon(p):
    """9 · Ribbon: one mint ribbon weaves through the whole set: under each card in the middle of an image, over it
    near the cuts, so it really looks woven, tying the features together like a gift. Dippy holds its end."""
    s = Strip(p, border=0)
    for i, t in enumerate(HEADS):
        s.head(i, t)
    pts = [(-50, 2300), (g(0, 500), 2750), (g(0, 1150), 2100), (g(1, 250), 760), (g(1, 1000), 1500), (g(2, 200), 2700),
           (g(2, 1100), 2300), (g(3, 250), 760), (g(3, 1100), 1500), (g(4, 250), 2750), (g(4, 900), 2500)]
    path = smooth(pts, 50)

    def band(segment):
        if len(segment) < 2:
            return
        shadow = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
        ImageDraw.Draw(shadow).line([(x, y + 22) for x, y in segment], fill=(10, 27, 46, 60), width=96, joint="curve")
        s.c.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(14)))
        layer = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
        dd = ImageDraw.Draw(layer)
        dd.line(segment, fill=(20, 160, 110, 255), width=100, joint="curve")
        dd.line(segment, fill=MINT + (255,), width=76, joint="curve")
        dd.line([(x, y - 14) for x, y in segment], fill=(170, 250, 215, 255), width=10, joint="curve")
        s.c.alpha_composite(layer)

    band(path)  # the whole ribbon, under the cards
    s.piece("card-stock", 0, 640, 1350, w=1080, rot=-4)
    s.piece("note-buy", 0, 640, 2280, w=1040, rot=3)
    s.piece("card-odds", 1, 660, 1650, h=1800, rot=3)
    s.piece("card-portfolio", 2, 660, 1560, h=1700, rot=-3)
    s.piece("card-crowd", 3, 640, 1350, w=1160, rot=3)
    s.piece("card-fear", 3, 660, 2150, w=1000, rot=-3)
    s.piece("widget-plans", 4, 640, 1300, w=1000, rot=-4)
    s.piece("watch", 4, 380, 2300, h=700, rot=-8)
    # …and over them again wherever it's near a cut, so it passes over one edge and under the next.
    run = []
    for x, y in path:
        if (x % W) < 110 or (x % W) > W - 110:
            run.append((x, y))
        elif run:
            band(run)
            run = []
    band(run)
    s.owl("wings", 4, 980, 2420, 520)
    s.owl("look-down-left", 1, 1320, 740, 300)
    s.owl("wink", 2, 1320, 2720, 280)
    return s


def big_numbers(p):
    """10 · Big Numbers: each image's one number as a giant sticker slapped on the feature it comes from, in front,
    never hiding what matters."""
    s = Strip(p, border=0)
    for i, t in enumerate(HEADS):
        s.head(i, t)

    def number(i, x, y, text, color, rot, size=360):
        f = C.font(C.ROUNDED, size, "Heavy")
        probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
        w = round(probe.textlength(text, font=f)) + 80
        img = Image.new("RGBA", (w, round(size * 1.3)), (0, 0, 0, 0))
        ImageDraw.Draw(img).text((w / 2, img.height / 2), text, font=f, fill=color, anchor="mm")
        img = img.crop(img.getbbox())
        s.layer(img, i, x, y, rot, border=30, shadow=0.9)

    s.piece("card-stock", 0, 640, 1420, w=1080, rot=-3, border=22)
    s.piece("note-buy", 0, 560, 2280, w=960, rot=3, border=22)
    number(0, 640, 2660, "−6%", CORAL, 8, 280)
    s.piece("card-odds", 1, 640, 1400, h=1560, rot=3, border=22)
    number(1, 880, 2530, "65%", GREEN, -7, 380)
    s.owl("wings", 1, 0, 2620, 400)
    s.piece("card-portfolio", 2, 660, 1420, h=1560, rot=-3, border=22)
    number(2, 700, 2560, "+15%", GREEN, 6, 340)
    s.piece("card-crowd", 3, 640, 1180, w=1140, rot=3, border=22)
    s.piece("card-fear", 3, 520, 1900, w=900, rot=-4, border=22)
    number(3, 1020, 2420, "59", AMBER, -8, 420)
    s.owl("look-up", 3, 300, 2620, 300)
    s.piece("widget-plans", 4, 640, 1350, w=1000, rot=3, border=22)
    number(4, 760, 2500, "24/7", NAVY, -6, 300)
    s.owl("wave", 4, 1080, 2140, 300, rot=8)
    return s


SETS = [
    ("01-sticker-bomb", "Sticker Bomb", sticker_bomb),
    ("02-price-line-ride", "Price Line Ride", price_ride),
    ("03-flight-path", "Flight Path", flight_path),
    ("04-navy-wave", "Navy Wave", navy_wave),
    ("05-night-to-day", "Night to Day", night_to_day),
    ("06-scrapbook", "Scrapbook", scrapbook),
    ("07-dippy-says", "Dippy Says", dippy_says),
    ("08-color-pop", "Color Pop", color_blobs),
    ("09-ribbon", "Ribbon", ribbon),
    ("10-big-numbers", "Big Numbers", big_numbers),
]


def render(raw, marketing, only=None):
    out = marketing / "Concepts" / "Stickers"
    out.mkdir(parents=True, exist_ok=True)
    p = F.Pieces(raw)
    rows = []
    for key, title, make in SETS:
        if only and key not in only:
            img = Image.open(out / key / "strip.png") if (out / key / "strip.png").exists() else None
            if img:
                rows.append((title, img))
            continue
        s = make(p)
        folder = out / key
        folder.mkdir(exist_ok=True)
        for n, image in enumerate(s.images(), 1):
            image.convert("RGB").save(folder / f"{n:02d}.png")
        # The strip as it reads on the App Store: images side by side with the store's small gap.
        h = 900
        w = round(W * h / H)
        strip = Image.new("RGB", (N * w + (N - 1) * 24, h), (255, 255, 255))
        for n, image in enumerate(s.images()):
            t = image.convert("RGB").resize((w, h), Image.LANCZOS)
            m = Image.new("L", (w, h), 0)
            ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), radius=30, fill=255)
            strip.paste(t, (n * (w + 24), 0), m)
        strip.save(folder / "strip.png")
        rows.append((title, strip))
        print("rendered", key, flush=True)
    sheet = Image.new("RGB", (rows[0][1].width + 60, len(rows) * (rows[0][1].height + 120) + 30), (255, 255, 255))
    d = ImageDraw.Draw(sheet)
    for i, (title, strip) in enumerate(rows):
        y = 30 + i * (strip.height + 120)
        d.text((30, y), f"{i + 1} · {title}", font=C.font(C.ROUNDED, 54, "Heavy"), fill=(0, 0, 0))
        sheet.paste(strip, (30, y + 80))
    sheet.save(out / "overview.png")


if __name__ == "__main__":
    render(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), set(sys.argv[3:]) or None)
