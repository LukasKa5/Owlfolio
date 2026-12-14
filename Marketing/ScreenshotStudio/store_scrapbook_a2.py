"""Set A, second round: Dippy's Scrapbook, the way the user wants it.

- Dippy never talks. He's in every image, somewhere new each time (perched on a card, peeking from below, flying
  across a cut between two images), in a new pose.
- Tape is solid, in the headline's own green, one or two strips at a time on different corners, never the same
  twice in a row.
- The notification is the notification itself, no white sticker edge behind it.
- Between every two images, something different carries you on: a hand-drawn arrow, Dippy's footprints, a paper
  plane, a price line that dips and recovers, a trail of sparkles, Dippy flying, a drifting feather, a loop arrow,
  a strip of tape holding the two pages together.
- The stories are what people want from a portfolio tracker and stock alarm: their portfolio, the dip alert, buy and
  sell zones, odds, what's inside their ETFs, beating the market, dividends, the biggest dips, the crowd, widgets.

Run (from Marketing/ScreenshotStudio):  python3 store_scrapbook_a2.py Raw ../AppStore/Scrapbook
Writes A-dippys-scrapbook/{iphone-6.9, iphone-6.3, mac, duo, watch} and strip previews.
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import store_floating as F
import store_scrapbook as S

NAVY, GREEN, MINT, AMBER, BLUE, CORAL = S.NAVY, S.GREEN, S.MINT, S.AMBER, S.BLUE, S.CORAL
N = 10
NO_STICKER = {"note-buy", "note-sell", "duo-tent"}


class Sheet:
    def __init__(self, kit, size, unit):
        self.kit = kit
        self.W, self.H = size
        self.u = unit
        self.c = F.background((self.W * N, self.H))
        self.rng = random.Random(21)
        self.last_tape = None

    def g(self, i, x):
        return self.W * i + x

    def head(self, i, text, top, size):
        white, mint = C.WHITE, C.MINT
        C.WHITE, C.MINT = NAVY, GREEN
        try:
            C.title(self.c, self.W * i, self.W, text, top, size)
        finally:
            C.WHITE, C.MINT = white, mint

    def put(self, image, gx, gy, rot=0, shadow=1.0):
        if rot:
            image = image.rotate(rot, resample=Image.BICUBIC, expand=True)
        left, top = gx - image.width / 2, gy - image.height / 2
        if shadow:
            C.shadowed(self.c, image, left, top, blur=round(40 * self.u), offset=round(26 * self.u), opacity=round(90 * shadow))
        else:
            C.paste_clipped(self.c, image, round(left), round(top))
        return image.size

    def piece(self, key, i, x, y, w, h, rot=0, tape=True):
        image = S.fit(self.kit.get(key), w, h)
        if key not in NO_STICKER:
            image = S.sticker(image, round(20 * self.u))
        pw, ph = image.size
        self.put(image, self.g(i, x), y, rot)
        if tape and key not in NO_STICKER:
            self.tape(i, x, y, pw, ph, rot)
        return pw, ph

    def tape(self, i, x, y, w, h, rot):
        """One or two strips of solid green tape, on corners picked at random, never the same pick twice in a row."""
        options = [("tl",), ("tr",), ("tl", "tr"), ("tl", "br"), ("tr", "bl"), ("top",), ("bl", "tr"), ("left",), ("right", "bl")]
        pick = getattr(self, "force_tape", None) or self.rng.choice([o for o in options if o != self.last_tape])
        self.force_tape = None
        self.last_tape = pick
        u = self.u
        a = math.radians(rot)

        def at(dx, dy):
            # A point on the card, turned with it.
            return (self.g(i, x) + dx * math.cos(a) + dy * math.sin(a), y - dx * math.sin(a) + dy * math.cos(a))

        spots = {
            "tl": (-w / 2 + 30 * u, -h / 2 + 30 * u, 42), "tr": (w / 2 - 30 * u, -h / 2 + 30 * u, -42),
            "bl": (-w / 2 + 30 * u, h / 2 - 30 * u, -42), "br": (w / 2 - 30 * u, h / 2 - 30 * u, 42),
            "top": (self.rng.uniform(-w * 0.15, w * 0.15), -h / 2 + 4 * u, self.rng.choice([-6, -3, 4, 7])),
            "left": (-w / 2 + 6 * u, self.rng.uniform(-h * 0.2, h * 0.1), 84), "right": (w / 2 - 6 * u, self.rng.uniform(-h * 0.2, h * 0.1), -84),
        }
        for name in pick:
            dx, dy, r = spots[name]
            t = S.tape(self.rng.uniform(190, 250) * u, 64 * u, GREEN, 255)
            px, py = at(dx, dy)
            self.put(t, px, py, r + rot + self.rng.uniform(-6, 6), shadow=0.35)

    def owl(self, pose, gx, bottom, h, flip=False, rot=0):
        o = self.kit.owl(pose, round(h))
        if flip:
            o = o.transpose(Image.FLIP_LEFT_RIGHT)
        if rot:
            o = o.rotate(rot, resample=Image.BICUBIC, expand=True)
        C.shadowed(self.c, o, gx - o.width / 2, bottom - o.height, blur=round(24 * self.u), offset=round(14 * self.u), opacity=60)

    def images(self):
        return [self.c.crop((self.W * i, 0, self.W * (i + 1), self.H)).convert("RGB") for i in range(N)]


# MARK: - What carries you from one image into the next

def arrow(s, x0, y0, x1, y1, bend=-120):
    d = ImageDraw.Draw(s.c)
    u = s.u
    mid = ((x0 + x1) / 2, (y0 + y1) / 2 + bend * u)
    for wobble in (0, 3):
        path = S.smooth([(x0, y0 + wobble), mid, (x1, y1 + wobble)], 24)
        d.line(path, fill=NAVY + (230,), width=round(9 * u), joint="curve")
    (ax, ay), (bx, by) = path[-5], path[-1]
    ang = math.atan2(by - ay, bx - ax)
    for da in (2.6, -2.6):
        d.line([(bx, by), (bx + 46 * u * math.cos(ang + da), by + 46 * u * math.sin(ang + da))], fill=NAVY + (230,), width=round(9 * u))


def footprints(s, x0, y0, x1, y1):
    """Dippy's tracks: three thick forward toes, a short back toe and a round pad, left and right in turn."""
    u = s.u
    steps = 6
    # Drawn with the toes trailing, so the row reads as pointing on into the next image.
    ang = math.atan2(y1 - y0, x1 - x0) + math.pi
    layer = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    col = GREEN + (255,)
    size = 46 * u
    for k in range(steps):
        t = k / (steps - 1)
        side = 1 if k % 2 else -1
        x = x0 + (x1 - x0) * t - math.sin(ang) * side * 30 * u
        y = y0 + (y1 - y0) * t + math.cos(ang) * side * 30 * u
        for da in (-0.55, 0, 0.55):
            a = ang + da
            tx, ty = x + size * math.cos(a), y + size * math.sin(a)
            d.line([(x, y), (tx, ty)], fill=col, width=round(11 * u))
            r = 7 * u
            d.ellipse((tx - r, ty - r, tx + r, ty + r), fill=col)
        bx, by = x - size * 0.45 * math.cos(ang), y - size * 0.45 * math.sin(ang)
        d.line([(x, y), (bx, by)], fill=col, width=round(10 * u))
        r = 13 * u
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)
    s.c.alpha_composite(layer)


def plane(s, x0, y0, x1, y1):
    """A paper plane that has looped across the cut, its dashed trail behind it."""
    d = ImageDraw.Draw(s.c)
    u = s.u
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2 - 90 * u
    loop = [(x0, y0), (cx - 60 * u, cy + 40 * u), (cx, cy - 90 * u), (cx + 70 * u, cy + 10 * u), (cx - 10 * u, cy + 60 * u), (x1 - 120 * u, y1)]
    S.dashed(d, S.smooth(loop, 30), NAVY + (200,), round(7 * u), round(26 * u), round(20 * u))
    p = Image.new("RGBA", (round(220 * u), round(150 * u)), (0, 0, 0, 0))
    pd = ImageDraw.Draw(p)
    w, h = p.size
    pd.polygon([(0, h * 0.45), (w, 0), (w * 0.42, h * 0.62)], fill=(255, 255, 255, 255), outline=NAVY + (255,))
    pd.polygon([(w * 0.42, h * 0.62), (w, 0), (w * 0.55, h)], fill=(225, 232, 240, 255), outline=NAVY + (255,))
    pd.line([(0, h * 0.45), (w, 0), (w * 0.42, h * 0.62), (w * 0.55, h), (w, 0)], fill=NAVY + (255,), width=round(5 * u))
    s.put(p, x1 - 40 * u, y1 - 30 * u, 12, shadow=0.5)


def priceline(s, x0, y0, x1, y1):
    """The app's green price line: it dips across the cut into a mint buy zone and recovers, ending in its dot."""
    u = s.u
    pts = []
    n = 60
    for k in range(n + 1):
        t = k / n
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t + 150 * u * math.exp(-((t - 0.45) / 0.16) ** 2) + 18 * u * math.sin(t * 40)
        pts.append((x, y))
    zone = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
    lo = max(p[1] for p in pts)
    ImageDraw.Draw(zone).rounded_rectangle((x0 + (x1 - x0) * 0.25, lo - 40 * u, x0 + (x1 - x0) * 0.65, lo + 26 * u), radius=round(16 * u), fill=MINT + (90,))
    s.c.alpha_composite(zone)
    glow = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).line(pts, fill=MINT + (160,), width=round(40 * u), joint="curve")
    s.c.alpha_composite(glow.filter(ImageFilter.GaussianBlur(14 * u)))
    d = ImageDraw.Draw(s.c)
    d.line(pts, fill=GREEN + (255,), width=round(12 * u), joint="curve")
    ex, ey = pts[-1]
    r = 20 * u
    d.ellipse((ex - r, ey - r, ex + r, ey + r), fill=(255, 255, 255), outline=GREEN, width=round(8 * u))


def sparkles(s, x0, y0, x1, y1):
    d = ImageDraw.Draw(s.c)
    u = s.u
    colors = [AMBER, GREEN, AMBER, MINT, GREEN, AMBER]
    for k in range(6):
        t = k / 5
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t - math.sin(t * math.pi) * 110 * u
        F.sparkle(d, x, y, (18 + 14 * math.sin(t * math.pi * 2.3) ** 2) * u + 8 * u, colors[k] + (255,))


def flying(s, x0, y0, x1, y1):
    """Dippy himself, flying across the cut, with a few motion lines behind him."""
    d = ImageDraw.Draw(s.c)
    u = s.u
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    s.owl("wings", cx, cy + 150 * u, 330 * u, rot=-10)


def feather(s, x0, y0, x1, y1):
    d = ImageDraw.Draw(s.c)
    u = s.u
    trail = [(x0, y0), ((x0 + x1) / 2 - 60 * u, y0 - 80 * u), ((x0 + x1) / 2 + 40 * u, y1 + 40 * u), (x1 - 80 * u, y1)]
    S.dashed(d, S.smooth(trail, 30), GREEN + (200,), round(6 * u), round(14 * u), round(16 * u))
    w, h = round(80 * u), round(240 * u)
    f = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(f)
    fd.ellipse((4, 10, w - 4, h - 30), fill=(255, 255, 255, 255), outline=(190, 200, 214, 255), width=round(4 * u))
    fd.line([(w / 2, 14), (w / 2, h - 2)], fill=(170, 180, 196, 255), width=round(5 * u))
    for k in range(1, 7):
        yy = 20 + k * (h - 60) / 7
        fd.line([(w / 2, yy), (8, yy - 22 * u)], fill=(200, 208, 220, 255), width=2)
        fd.line([(w / 2, yy), (w - 8, yy - 22 * u)], fill=(200, 208, 220, 255), width=2)
    s.put(f, x1 - 40 * u, y1, -55, shadow=0.4)


def loop(s, x0, y0, x1, y1):
    d = ImageDraw.Draw(s.c)
    u = s.u
    cx = (x0 + x1) / 2
    pts = [(x0, y0), (cx - 40 * u, y0 - 30 * u), (cx + 50 * u, y0 - 170 * u), (cx - 50 * u, y0 - 190 * u), (cx - 40 * u, y0 - 60 * u), (x1, y1)]
    path = S.smooth(pts, 30)
    S.dashed(d, path, NAVY + (220,), round(9 * u), round(30 * u), round(20 * u))
    (ax, ay), (bx, by) = path[-6], path[-1]
    ang = math.atan2(by - ay, bx - ax)
    # The line always runs into the head: a solid last stretch, so the dash pattern never leaves the head floating.
    d.line([(bx - 34 * u * math.cos(ang), by - 34 * u * math.sin(ang)), (bx, by)], fill=NAVY + (220,), width=round(9 * u))
    for da in (2.6, -2.6):
        d.line([(bx, by), (bx + 44 * u * math.cos(ang + da), by + 44 * u * math.sin(ang + da))], fill=NAVY + (220,), width=round(9 * u))


def tape_join(s, x0, y0, x1, y1):
    """A strip of the green tape holding the two pages together across the cut."""
    u = s.u
    t = S.tape(math.dist((x0, y0), (x1, y1)) * 0.9, 76 * u, GREEN, 255)
    s.put(t, (x0 + x1) / 2, (y0 + y1) / 2, -math.degrees(math.atan2(y1 - y0, x1 - x0)) + 8, shadow=0.35)


LINKS = [footprints, priceline, plane, sparkles, flying, loop, feather, arrow, tape_join]


def link(s, kind, seam, y0, y1=None, reach=260):
    """Draws link `kind` across the cut after image `seam`, from `reach` before the cut to `reach` after it."""
    x = s.W * (seam + 1)
    kind(s, x - reach * s.u, y0, x + reach * s.u, y1 if y1 is not None else y0)


# MARK: - iPhone

IPHONE_HEADS = [
    "Track your\n*portfolio.*",
    "Never miss\n*the dip.*",
    "Set your\n*buy & sell zones.*",
    "See the odds\n*before you buy.*",
    "See inside\n*your ETFs.*",
    "Beat\n*the market?*",
    "Watch your\n*income grow.*",
    "Find the\n*biggest dips.*",
    "See what\n*the crowd does.*",
    "Right on your\n*Home Screen.*",
]


def iphone(kit):
    W, H = 1320, 2868
    s = Sheet(kit, (W, H), 1.0)
    for i, t in enumerate(IPHONE_HEADS):
        s.head(i, t, 200, 156)
    g = s.g
    # 1 · Portfolio: the card big and tilted, its widget slapped on below, Dippy perched on the card's corner.
    s.piece("portfolio", 0, 610, 1460, 1040, 1480, -4)
    s.piece("widget-portfolio", 0, 800, 2470, 800, 380, 5)
    s.owl("wave", g(0, 1110), 800, 280)
    # 2 · The dip: the stock, its alert landing across it, Dippy surprised from the bottom corner.
    s.piece("stock", 1, 690, 1250, 1040, 1180, 3)
    s.piece("note-buy", 1, 640, 2040, 1140, 400, -4)
    s.owl("surprise", g(1, 240), 2840, 430)
    # 3 · Buy & sell zones: the plan and an alert card, Dippy winking beside them.
    s.piece("plan", 2, 640, 1080, 1120, 900, -3)
    s.piece("alert-card", 2, 700, 1960, 960, 760, 4)
    s.owl("wink", g(2, 660), 2850, 380)
    # 4 · Odds: the card tall, Dippy perched on its top left, looking down at it.
    s.piece("odds", 3, 700, 1560, 1080, 1600, 3)
    s.owl("look-down-left", g(3, 250), 820, 270, flip=True)
    # 5 · ETFs: what's inside, and how much two funds overlap.
    s.piece("etf-inside", 4, 590, 1460, 980, 1320, -3)
    s.piece("overlap", 4, 860, 2420, 760, 520, 5)
    s.owl("look-left", g(4, 230), 2840, 360, flip=True)
    # 6 · Beat the market.
    s.piece("matchup", 5, 660, 1500, 1100, 1460, -4)
    s.owl("blush", g(5, 270), 2840, 400)
    # 7 · Income: the goal ring and the positions that pay it.
    s.piece("income", 6, 640, 880, 1100, 400, 3)
    s.piece("positions", 6, 690, 1650, 1080, 900, -3)
    s.owl("wings", g(6, 1000), 2840, 440)
    # 8 · The biggest dips.
    s.piece("scanner", 7, 650, 1380, 1100, 1260, 3)
    s.owl("look-left", g(7, 560), 2840, 420)
    # 9 · The crowd.
    s.piece("crowd", 8, 640, 1130, 1100, 1000, -3)
    s.piece("fear", 8, 720, 2030, 980, 560, 4)
    s.owl("look-up", g(8, 260), 2840, 400)
    # 10 · Widgets and the Watch.
    s.piece("widget-plans", 9, 600, 1250, 940, 980, -4)
    s.piece("widget-nvda", 9, 320, 2120, 430, 430, -7)
    s.piece("watch", 9, 930, 2180, 520, 760, 8, tape=False)
    s.owl("wave", g(9, 600), 2850, 360)
    # Between the images, each time something new.
    link(s, footprints, 0, 2790, 2800, 300)
    link(s, priceline, 1, 2560, 2480)
    link(s, plane, 2, 2640, 2560)
    link(s, sparkles, 3, 2360, 2330)
    link(s, flying, 4, 720, 720, 150)
    link(s, loop, 5, 2700, 2660)
    link(s, feather, 6, 600, 660)
    link(s, arrow, 7, 2420, 2380)
    link(s, tape_join, 8, 2700, 2620, 200)
    return s.images()


# MARK: - Mac

MAC = [
    ("Track your *portfolio*\non your Mac.", "mac-home", None, "wave"),
    ("Never miss\n*the dip.*", "mac-alerts", "note-buy", "surprise"),
    ("See the odds\n*before you buy.*", "mac-odds", None, "look-down-left"),
    ("See what\n*the crowd does.*", "mac-flock", None, "look-up"),
    ("Beat\n*the market?*", "mac-matchup", None, "blush"),
    ("Set your\n*buy & sell zones.*", "zone-editor", "plan", "wink"),
    ("See inside\n*your ETFs.*", "etf-inside", "overlap", "look-down-left"),
    ("Find the\n*biggest dips.*", "scanner", "stock", "look-down-left"),
    ("Watch your\n*income grow.*", "positions", "income", "wings"),
    ("Widgets on your\n*desktop and wrist.*", "widget-plans", "watch", "wave"),
]


def mac(kit):
    W, H = 2880, 1800
    s = Sheet(kit, (W, H), 1.0)
    for i, (head, main, acc, pose) in enumerate(MAC):
        s.head(i, head, 90, 116)
        left = i % 2 == 0
        tilt = -2 if left else 2
        if main.startswith("mac-"):
            mx = 1600 if left else 1280
            pw, ph = s.piece(main, i, mx, 1040, 2000, 1160, tilt)
            if acc:
                s.piece(acc, i, mx + (620 if left else -620), 1470, 900, 300, -tilt)
            # Dippy perched on the window's top corner, or standing beside it.
            if i % 3 == 0:
                s.owl(pose, s.g(i, mx - pw / 2 + 140), 1040 - ph / 2 + 50, 260, flip=not left)
            else:
                s.owl(pose, s.g(i, 460 if left else W - 460), 1760, 420, flip=not left)
        else:
            a, b = (1180, 2080) if left else (800, 1700)
            s.piece(main, i, a, 1010, 1000, 1080, tilt)
            if acc:
                s.piece(acc, i, b, 1060, 780, 1000, -tilt * 2, tape=acc != "watch")
            s.owl(pose, s.g(i, 460 if left else W - 460), 1760, 440, flip=not left)
    kinds = [arrow, footprints, priceline, plane, sparkles, loop, feather, flying, tape_join]
    for seam, kind in enumerate(kinds):
        link(s, kind, seam, 1600 if kind is not flying else 1500, None, 190)
    return s.images()


# MARK: - iPhone Duo

DUO = [
    ("Track your\n*portfolio.*", "duo-inner-home", None, "wave"),
    ("Stand it up.\n*Watch the market.*", "desk-mode", "duo-tent", "wings"),
    ("Alerts on\n*the outside.*", "duo-outer-lock", None, "surprise"),
    ("The odds,\n*unfolded.*", "duo-inner-odds", None, "look-down-left"),
    ("Your zones,\n*on your desk.*", "desk-mode-plans", None, "wink"),
    ("See what\n*the crowd does.*", "duo-inner-flock", None, "look-up"),
    ("The crowd,\n*live on your desk.*", "desk-mode-flock", None, "blush"),
    ("Set your zones\n*on the go.*", "duo-outer-plan", None, "wink"),
    ("Smart alerts,\n*one tap.*", "duo-outer-smart", None, "look-left"),
    ("See inside\n*your ETFs.*", "etf-inside", "overlap", "wings"),
]


def duo(kit):
    W, H = 2007, 2853
    s = Sheet(kit, (W, H), 1.3)
    for i, (head, main, acc, pose) in enumerate(DUO):
        s.head(i, head, 210, 168)
        tilt = -3 if i % 2 == 0 else 3
        left = i % 2 == 0
        if main.startswith("desk"):
            s.piece(main, i, W / 2, 1360 if acc else 1500, 1820, 1300, tilt)
            if acc == "duo-tent":
                s.piece("duo-tent", i, W / 2 + 330, 2330, 1200, 760, 0)
        elif main.startswith("duo-"):
            s.piece(main, i, W / 2 + (90 if left else -90), 1480, 1400, 1520, tilt)
        else:
            s.piece(main, i, W / 2 - 300, 1450, 1050, 1450, tilt)
            if acc:
                s.piece(acc, i, W / 2 + 470, 2120, 860, 600, -tilt)
        ox = 600 if left else W - 600
        if acc:
            ox = 520
        s.owl(pose, s.g(i, ox), 2830, 520, flip=not left)
    kinds = [footprints, sparkles, priceline, arrow, plane, loop, feather, sparkles, tape_join]
    for seam, kind in enumerate(kinds):
        link(s, kind, seam, 2640 if kind is not flying else 2560, None, 190)
    return s.images()


def render(raw, out):
    kit = S.Kit(raw)
    base = out / "A-dippys-scrapbook"
    for device, make in (("iphone-6.9", iphone), ("mac", mac), ("duo", duo)):
        images = make(kit)
        folder = base / device
        folder.mkdir(parents=True, exist_ok=True)
        for old in folder.glob("*.png"):
            old.unlink()
        for n, image in enumerate(images, 1):
            image.save(folder / f"{n:02d}.png")
            if device == "iphone-6.9":
                small = base / "iphone-6.3"
                small.mkdir(parents=True, exist_ok=True)
                image.resize((1206, 2622), Image.LANCZOS).save(small / f"{n:02d}.png")
        S.strip(images, base / f"{device}-strip.png")
        print("rendered", device, flush=True)
    S.watch(raw, base / "watch")


if __name__ == "__main__":
    render(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
