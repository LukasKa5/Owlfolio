"""Owlfolio's App Store images as a scrapbook: three sets (Dippy's Scrapbook, Field Notes, Board Game), each ten images
for iPhone (6.9" and 6.3"), Mac and iPhone Duo, plus the Watch screens.

Each set is drawn as one long sheet and cut into images, so the tour path along the bottom, and things on it, run on
from one image into the next. Dippy is the guide: he stands on the path in every image, a new pose each time, and says
what you're looking at in his own handwriting. The pieces are the app's real cards, cut at their own edges from
today's captures (pieces_v3.py), full Mac and Duo screens where those devices are the point.

Run (from Marketing/ScreenshotStudio):  python3 store_scrapbook.py Raw ../AppStore/Scrapbook [a b c]
"""

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

import compose as C
import creator_kit as K
import store_floating as F

NAVY, GREEN, MINT, AMBER, BLUE = F.NAVY, F.GREEN, F.MINT, F.AMBER, F.BLUE
CORAL = (255, 107, 107)
STICKY = (255, 224, 130)
HAND = "/System/Library/Fonts/Supplemental/Bradley Hand Bold.ttf"
N = 10


def hand(size):
    return ImageFont.truetype(HAND, round(size))


# MARK: - The app's pieces

class Kit:
    def __init__(self, raw):
        self.raw = raw
        self.floating = F.Pieces(raw)
        self.cache = {}

    def get(self, key):
        if key in self.cache:
            return self.cache[key]
        cut = self.raw / "v3" / "pieces" / f"{key}.png"
        icon = Image.open(self.raw / "app-icon.png").convert("RGBA")
        notes = {
            "note-buy": ("NVDA entered your buy zone", "Now $211.38, inside $206.35–$217.80. Your plan: buy 3 shares."),
            "note-sell": ("MSFT is close to your sell zone", "Now $543.45, just 8% away. Ready to take some profit?"),
        }
        if cut.exists():
            piece = Image.open(cut).convert("RGBA")
        elif key in notes:
            piece = K.notification(icon, *notes[key], "now", scale=3)
            piece = piece.crop(piece.getbbox())
        elif key.startswith("widget-") or key == "watch":
            piece = self.floating.get(key)
        elif key.startswith("mac-"):
            piece = F.rounded(Image.open(self.raw / f"macreal-{key[4:]}.png").convert("RGB"), 34)
        elif key.startswith("duo-") and key != "duo-tent":
            piece = F.rounded(Image.open(self.raw / f"{key}.png").convert("RGB"), 96)
        elif key.startswith("desk"):
            piece = F.rounded(Image.open(self.raw / f"{key}.png").convert("RGB"), 80)
        elif key == "duo-tent":
            piece = tent(self.raw)
        else:
            raise KeyError(key)
        self.cache[key] = piece
        return piece

    def owl(self, pose, h):
        return C.owl_image(self.raw, pose, h)


# MARK: - Drawing

def tent(raw):
    """iPhone Duo standing as a tent. The render's back half is one flat grey; here it gets brushed titanium's light
    (bright along the hinge, darker toward the desk, a soft sheen across it) and a crisp rim, and the baked shadow is
    kept only where it's actually under the phone, so the model sits on any background without a cut-off halo."""
    image = Image.open(raw / "duo-tent-3d.png").convert("RGBA")
    a = np.asarray(image).astype(float)
    rgb, alpha = a[..., :3], a[..., 3]
    flat = (alpha > 250) & (np.abs(rgb - np.array([155, 157, 165])).sum(-1) < 14)
    ys, xs = np.where(flat)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    h, w = alpha.shape
    gx = (np.arange(w)[None, :] - x0) / max(1, x1 - x0)
    gy = (np.arange(h)[:, None] - y0) / max(1, y1 - y0)
    # Light from the top right: bright at the hinge, falling off toward the bottom left, with a diagonal sheen.
    light = 0.55 + 0.35 * (1 - gy) + 0.15 * gx + 0.12 * np.exp(-((gx - gy * 0.6 - 0.35) / 0.12) ** 2)
    base = np.array([176, 181, 192])
    shaded = np.clip(base[None, None, :] * light[..., None], 0, 255)
    rgb[flat] = shaded[flat]
    # A thin bright rim where the flat panel meets the transparent background.
    edge = flat & ~np.roll(flat, 3, axis=1)
    rgb[edge] = [232, 235, 240]
    shadow = alpha < 250
    a[..., 3] = np.where(shadow, alpha * 0.7, alpha)
    out = Image.fromarray(np.dstack([rgb, a[..., 3]]).astype(np.uint8), "RGBA")
    return out.crop(out.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox())


def fit(image, w, h):
    k = min(w / image.width, h / image.height)
    return image.resize((max(1, round(image.width * k)), max(1, round(image.height * k))), Image.LANCZOS)


def sticker(image, border=22):
    pad = border + 4
    canvas = Image.new("RGBA", (image.width + pad * 2, image.height + pad * 2), (0, 0, 0, 0))
    canvas.alpha_composite(image, (pad, pad))
    k = 4
    small = canvas.getchannel("A").resize((max(1, canvas.width // k), max(1, canvas.height // k)), Image.BILINEAR)
    small = small.point(lambda a: 255 if a > 40 else 0).filter(ImageFilter.MaxFilter(max(3, (border // k) * 2 + 1)))
    edge = small.resize(canvas.size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(1.2))
    white = Image.new("RGBA", canvas.size, (255, 255, 255, 255))
    white.putalpha(edge)
    white.alpha_composite(canvas)
    return white


def polaroid(image, caption, scale=1.0):
    side, top, bottom = round(34 * scale), round(34 * scale), round(150 * scale)
    frame = Image.new("RGBA", (image.width + side * 2, image.height + top + bottom), (255, 255, 255, 255))
    frame.alpha_composite(image, (side, top))
    if caption:
        d = ImageDraw.Draw(frame)
        f = hand(70 * scale)
        d.text((frame.width / 2, image.height + top + bottom / 2), caption, font=f, fill=NAVY, anchor="mm")
    return frame


def tape(w, h, color, alpha=175, stripes=None):
    """Washi tape: a translucent strip with torn, zig-zag ends, striped if asked."""
    t = Image.new("RGBA", (round(w), round(h)), (0, 0, 0, 0))
    d = ImageDraw.Draw(t)
    teeth = 7
    left = [(0 if k % 2 == 0 else 10, h * k / teeth) for k in range(teeth + 1)]
    right = [(w - (0 if k % 2 == 0 else 10), h * k / teeth) for k in range(teeth, -1, -1)]
    d.polygon(left + right, fill=color + (alpha,))
    if stripes:
        stripe = Image.new("RGBA", t.size, (0, 0, 0, 0))
        sd = ImageDraw.Draw(stripe)
        for x in range(-round(h), round(w), 44):
            sd.polygon([(x, h), (x + 20, h), (x + 20 + h, 0), (x + h, 0)], fill=stripes + (alpha,))
        t.alpha_composite(Image.composite(stripe, Image.new("RGBA", t.size, (0, 0, 0, 0)), t.getchannel("A")))
    return t


def clip():
    """A paper clip, drawn in two loops of steel."""
    w, h = 90, 250
    c = Image.new("RGBA", (w + 20, h + 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(c)
    steel = (150, 160, 175, 255)
    d.rounded_rectangle((10, 10, 10 + w, 10 + h), radius=w // 2, outline=steel, width=12)
    d.rounded_rectangle((30, 50, 30 + w - 40, 10 + h - 20), radius=(w - 40) // 2, outline=steel, width=12)
    d.rectangle((30 + (w - 40) // 2, 40, 10 + w - 12, 120), fill=(0, 0, 0, 0))
    return c


def bubble(text, size=62, outline=NAVY, fill=(255, 255, 255), tail="left", width=None):
    """Dippy's speech bubble: his handwriting, a hand-drawn edge and a tail pointing back at him."""
    f = hand(size)
    probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    lines = text.split("\n")
    tw = max(probe.textlength(line, font=f) for line in lines)
    w = round(width or tw + size * 1.4)
    lh = size * 1.18
    h = round(len(lines) * lh + size * 0.9)
    pad = 60
    b = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(b)
    d.rounded_rectangle((pad, pad, pad + w, pad + h), radius=min(60, h // 2), fill=fill + (255,), outline=outline + (255,), width=7)
    if tail == "left":
        pts = [(pad + 6, pad + h * 0.55), (pad - 52, pad + h * 0.95), (pad + 6, pad + h * 0.8)]
    elif tail == "right":
        pts = [(pad + w - 6, pad + h * 0.55), (pad + w + 52, pad + h * 0.95), (pad + w - 6, pad + h * 0.8)]
    else:  # down
        pts = [(pad + w * 0.3, pad + h - 6), (pad + w * 0.22, pad + h + 52), (pad + w * 0.42, pad + h - 6)]
    d.polygon(pts, fill=fill + (255,))
    d.line([pts[0], pts[1], pts[2]], fill=outline + (255,), width=7, joint="curve")
    y = pad + size * 0.45
    for line in lines:
        d.text((pad + w / 2, y + lh / 2), line, font=f, fill=NAVY, anchor="mm")
        y += lh
    return b


def sticky(text, size=60, w=520):
    f = hand(size)
    lines = text.split("\n")
    probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    w = max(w, round(max(probe.textlength(line, font=f) for line in lines) + size * 1.4))
    h = round(len(lines) * size * 1.2 + size * 1.6)
    n = Image.new("RGBA", (w, max(h, round(w * 0.62))), STICKY + (255,))
    d = ImageDraw.Draw(n)
    d.polygon([(w, n.height - 70), (w, n.height), (w - 70, n.height)], fill=(236, 200, 100, 255))
    y = (n.height - len(lines) * size * 1.2) / 2
    for line in lines:
        d.text((w / 2, y + size * 0.6), line, font=f, fill=NAVY, anchor="mm")
        y += size * 1.2
    return n


def label(text, size, color=GREEN):
    f = hand(size)
    probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    lines = text.split("\n")
    w = round(max(probe.textlength(line, font=f) for line in lines)) + 40
    img = Image.new("RGBA", (w, round(len(lines) * size * 1.2 + 30)), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k, line in enumerate(lines):
        d.text((w / 2, 15 + size * 0.6 + k * size * 1.2), line, font=f, fill=color, anchor="mm")
    return img


def star(d, x, y, r, color, width=7):
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        rr = r if k % 2 == 0 else r * 0.45
        pts.append((x + rr * math.cos(a), y + rr * math.sin(a)))
    d.line(pts + [pts[0]], fill=color, width=width, joint="curve")


def smooth(points, steps=30):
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


def dashed(d, path, color, width, dash=40, gap=30):
    acc, on = 0.0, True
    for a, b in zip(path, path[1:]):
        if on:
            d.line([a, b], fill=color, width=width)
        acc += math.dist(a, b)
        if acc > (dash if on else gap):
            acc, on = 0.0, not on


def footprint(d, x, y, angle, size, color):
    """Dippy's three-toed print."""
    for da in (-0.5, 0, 0.5):
        a = angle + da
        d.line([(x, y), (x + size * math.cos(a), y + size * math.sin(a))], fill=color, width=max(4, round(size / 6)))
    d.ellipse((x - size * 0.18, y - size * 0.18, x + size * 0.18, y + size * 0.18), fill=color)


# MARK: - The sheet

class Sheet:
    def __init__(self, kit, style, size, count, unit):
        self.kit, self.style = kit, style
        self.W, self.H = size
        self.count = count
        self.u = unit
        self.c = background(style, self.W * count, self.H, unit)
        self.rng = random.Random(7)

    def g(self, i, x):
        return self.W * i + x

    def head(self, i, text, top, size):
        white, mint = C.WHITE, C.MINT
        C.WHITE, C.MINT = NAVY, GREEN
        try:
            C.title(self.c, self.W * i, self.W, text, top, size)
        finally:
            C.WHITE, C.MINT = white, mint

    def put(self, image, i, x, y, rot=0, shadow=1.0):
        if rot:
            image = image.rotate(rot, resample=Image.BICUBIC, expand=True)
        left, top = self.g(i, x) - image.width / 2, y - image.height / 2
        if shadow:
            C.shadowed(self.c, image, left, top, blur=round(40 * self.u), offset=round(26 * self.u), opacity=round(90 * shadow))
        else:
            C.paste_clipped(self.c, image, round(left), round(top))
        return left, top, image.width, image.height

    def piece(self, key, i, x, y, w, h, rot=0, caption=None, deco=True):
        """One of the app's pieces, dressed in the set's style: a sticker and tape, a clipped page, or a polaroid."""
        image = fit(self.kit.get(key), w, h)
        s, u = self.style, self.u
        if s == "a":
            image = sticker(image, round(20 * u))
        elif s == "c" and caption is not None:
            image = polaroid(image, caption, u)
        else:
            image = sticker(image, round(10 * u)) if s == "c" else image
        left, top, pw, ph = self.put(image, i, x, y, rot)
        if not deco:
            return
        cx = self.g(i, x)
        if s == "a":
            # Taped across the two top corners, diagonally, so the tape never covers what the card says.
            for side, r in ((-1, 42), (1, -42)):
                t = tape(230 * u, 70 * u, MINT)
                self.put(t, i, x + side * (image.width / 2 - 34 * u), y - image.height / 2 + 34 * u, r, shadow=0.15)
        elif s == "b":
            # A push pin through the top edge, in the card's padding, so it never covers what the card says.
            r = round(34 * u)
            pin = Image.new("RGBA", (r * 3, r * 3), (0, 0, 0, 0))
            pd = ImageDraw.Draw(pin)
            pd.ellipse((r // 2, r // 2, r // 2 + r * 2, r // 2 + r * 2), fill=CORAL + (255,))
            pd.ellipse((r, r * 0.8, r * 1.6, r * 1.4), fill=(255, 190, 190, 255))
            self.put(pin, i, x, y - image.height / 2 - 12 * u, 0, shadow=0.6)
        else:
            colors = [(MINT, (255, 255, 255)), (AMBER, (255, 255, 255)), (CORAL, (255, 255, 255)), (BLUE, (255, 255, 255))]
            col, stripe = colors[self.rng.randrange(4)]
            t = tape(300 * u, 84 * u, col, 190, stripes=stripe)
            self.put(t, i, x, y - image.height / 2 + 6 * u, rot + self.rng.choice([-4, 3, 6]), shadow=0.15)

    def owl(self, pose, i, x, bottom, h, flip=False):
        o = self.kit.owl(pose, h)
        if flip:
            o = o.transpose(Image.FLIP_LEFT_RIGHT)
        C.shadowed(self.c, o, self.g(i, x) - o.width / 2, bottom - o.height, blur=round(24 * self.u), offset=round(14 * self.u), opacity=60)
        return o.width

    def say(self, text, i, x, y, tail, size):
        if self.style == "b":
            n = sticky(text, size * 0.9, round(560 * self.u))
            self.put(n, i, x, y, 4 if tail == "left" else -4, shadow=0.7)
            self.put(tape(200 * self.u, 64 * self.u, (240, 240, 235), 200), i, x, y - n.height / 2, 0, shadow=0.1)
        else:
            b = bubble(text, size, tail=tail)
            self.put(b, i, x, y, 0, shadow=0.5)

    def images(self):
        return [self.c.crop((self.W * i, 0, self.W * (i + 1), self.H)).convert("RGB") for i in range(self.count)]


def background(style, w, h, u):
    base = F.background((w, h))
    d = ImageDraw.Draw(base)
    if style == "b":
        # Dot-grid paper.
        step = round(54 * u)
        dots = Image.new("RGBA", base.size, (0, 0, 0, 0))
        dd = ImageDraw.Draw(dots)
        for y in range(step, h, step):
            for x in range(step // 2, w, step):
                dd.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(170, 184, 200, 150))
        base.alpha_composite(dots)
    return base


# MARK: - The tour path along the bottom, with Dippy's stops

def tour(sheet, stops, y, u):
    """The path Dippy walks along, through every image: a doodled line with his footprints (a), a pencil line with
    numbered stops (b), or board-game tiles (c). `stops` are (image, local x) where he stands."""
    s = sheet.style
    pts = [(-40, y + 30 * u)]
    for i, x in stops:
        pts.append((sheet.g(i, x), y))
        # a soft wave between stops
        pts.append((sheet.g(i, x) + sheet.W * 0.5, y + (40 if i % 2 else -40) * u))
    pts.append((sheet.W * sheet.count + 40, y))
    path = smooth(pts, 40)
    layer = Image.new("RGBA", sheet.c.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    if s == "a":
        dashed(d, path, GREEN + (230,), round(14 * u), round(40 * u), round(28 * u))
        for k in range(0, len(path) - 8, 34):
            (x0, y0), (x1, y1) = path[k], path[k + 6]
            a = math.atan2(y1 - y0, x1 - x0)
            off = (1 if (k // 34) % 2 else -1) * 26 * u
            footprint(d, x0 - math.sin(a) * off, y0 + math.cos(a) * off - 64 * u, a, 34 * u, NAVY + (120,))
    elif s == "b":
        d.line(path, fill=(120, 130, 145, 170), width=round(8 * u), joint="curve")
        f = C.font(C.ROUNDED, 54 * u, "Heavy")
        for n, (i, x) in enumerate(stops, 1):
            cx = sheet.g(i, x) + (190 if x < sheet.W / 2 else -190) * u
            cy = y + 10 * u
            r = 46 * u
            d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(255, 255, 255, 255), outline=NAVY + (255,), width=round(7 * u))
            d.text((cx, cy), str(n), font=f, fill=NAVY, anchor="mm")
    else:
        colors = [MINT, AMBER, CORAL, BLUE]
        size = 96 * u
        step = size * 1.55
        acc, k = 0.0, 0
        f = C.font(C.ROUNDED, 50 * u, "Heavy")
        for a, b in zip(path, path[1:]):
            acc += math.dist(a, b)
            if acc >= step:
                acc = 0
                x, yy = b
                tile = Image.new("RGBA", (round(size), round(size)), (0, 0, 0, 0))
                ImageDraw.Draw(tile).rounded_rectangle((0, 0, size - 1, size - 1), radius=round(26 * u),
                                                       fill=colors[k % 4] + (255,), outline=(255, 255, 255, 255), width=round(8 * u))
                ang = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
                tile = tile.rotate(-ang, resample=Image.BICUBIC, expand=True)
                layer.alpha_composite(tile, (round(x - tile.width / 2), round(yy - tile.height / 2)))
                k += 1
        for n, (i, x) in enumerate(stops, 1):
            cx, cy = sheet.g(i, x) + (200 if x < sheet.W / 2 else -200) * u, y
            r = 86 * u
            d.ellipse((cx - r, cy - r * 0.62, cx + r, cy + r * 0.62), fill=(255, 255, 255, 255), outline=NAVY + (255,), width=round(8 * u))
            label_text = "START" if n == 1 else ("★" if n == len(stops) else str(n))
            d.text((cx, cy + 2 * u), label_text, font=C.font(C.ROUNDED, (40 if n == 1 else 56) * u, "Heavy"), fill=NAVY, anchor="mm")
    shadow = Image.new("RGBA", sheet.c.size, (0, 0, 0, 0))
    shadow.paste((10, 27, 46, 40), (0, round(10 * u)), layer.getchannel("A"))
    sheet.c.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(10 * u)))
    sheet.c.alpha_composite(layer)


# MARK: - Stories

IPHONE = [
    # headline, pieces, Dippy's pose and line
    dict(head="Track your\n*portfolio.*", lay="single", main="portfolio", cap="my portfolio", pose="wave",
         say="Hi, I'm Dippy!\nLet me show you around."),
    dict(head="Never miss\n*the dip.*", lay="note", main="stock", acc="note-buy", cap="NVDA", pose="surprise",
         say="I tell you the second\nit hits your price."),
    dict(head="See the odds\n*before you buy.*", lay="single", main="odds", cap="the odds", pose="look-down-left",
         say="65 of 100 paths\nreach your zone!"),
    dict(head="Set your plan\n*just once.*", lay="two", main="plan", acc="alert-card", cap="my plan", pose="wink",
         say="Set it once.\nI watch 24/7."),
    dict(head="Find today's\n*best dips.*", lay="single", main="scanner", cap="dip scanner", pose="look-left",
         say="Fresh dips,\nevery single day."),
    dict(head="Test it\n*before you buy.*", lay="single", main="backtest", cap="every dip", pose="wings",
         say="Every 10% dip\nwould've made +21.6%!"),
    dict(head="See what\n*the crowd does.*", lay="two", main="crowd", acc="fear", cap="the flock", pose="look-up",
         say="284 investors,\nall anonymous."),
    dict(head="Beat\n*the market?*", lay="single", main="matchup", cap="me vs S&P", pose="blush",
         say="You're ahead\nof the S&P 500!"),
    dict(head="Watch your\n*income grow.*", lay="income", main="income", acc="positions", cap="dividends", pose="wink",
         say="$43 a month,\nand growing!"),
    dict(head="Right on your\n*Home Screen.*", lay="widgets", main="widget-plans", cap="widgets", pose="wings",
         say="See you on\nyour wrist!"),
]

MAC = [
    dict(head="Track your *portfolio*\non your Mac.", main="mac-home", pose="wave", say="Hi, I'm Dippy!\nWelcome to your Mac."),
    dict(head="Never miss\n*the dip.*", main="mac-alerts", acc="note-buy", pose="surprise", say="I'll ping you\nright away."),
    dict(head="See the odds\n*before you buy.*", main="mac-odds", pose="look-down-left", say="65 of 100 paths\nreach your zone!"),
    dict(head="See what\n*the crowd does.*", main="mac-flock", pose="look-up", say="284 investors,\nall anonymous."),
    dict(head="Beat\n*the market?*", main="mac-matchup", pose="blush", say="You beat the\nS&P 500 by 41 points!"),
    dict(head="Find today's\n*best dips.*", main="scanner", acc="stock", pose="look-left", say="Fresh dips,\nevery day."),
    dict(head="Test it\n*before you buy.*", main="backtest", acc="odds", pose="wings", say="Every 10% dip\nwould've made +21.6%!"),
    dict(head="Set your plan\n*just once.*", main="alert-card", acc="plan", pose="wink", say="Set it once.\nI watch 24/7."),
    dict(head="Watch your\n*income grow.*", main="positions", acc="income", pose="wink", say="$43 a month,\nand growing!"),
    dict(head="Widgets on your\n*desktop and wrist.*", main="widget-plans", acc="watch", pose="wings", say="See you\nall day long!"),
]

DUO = [
    dict(head="Unfold your\n*portfolio.*", main="duo-inner-home", pose="wave", say="Hi, I'm Dippy!\nUnfold me."),
    dict(head="Stand it up.\n*Watch the market.*", main="desk-mode", acc="duo-tent", pose="wings", say="Desk mode,\nlive all day."),
    dict(head="Alerts on\n*the outside.*", main="duo-outer-lock", pose="surprise", say="Just glance.\nNo unfolding."),
    dict(head="The odds,\n*unfolded.*", main="duo-inner-odds", pose="look-down-left", say="More room\nfor the odds."),
    dict(head="Your plans,\n*on your desk.*", main="desk-mode-plans", pose="wink", say="Your zones,\nat a glance."),
    dict(head="See what\n*the crowd does.*", main="duo-inner-flock", pose="look-up", say="284 investors,\nall anonymous."),
    dict(head="The crowd,\n*live on your desk.*", main="desk-mode-flock", pose="blush", say="The flock,\nlive."),
    dict(head="Set your plan\n*on the go.*", main="duo-outer-plan", pose="wink", say="Set it once.\nI watch 24/7."),
    dict(head="Smart alerts,\n*one tap.*", main="duo-outer-smart", pose="look-left", say="Golden cross?\nI'll tell you."),
    dict(head="Test it\n*before you buy.*", main="backtest", acc="scanner", pose="wings", say="Every 10% dip\nwould've made +21.6%!"),
]


def mirror(style):
    return style == "b"


# MARK: - iPhone

def iphone(kit, style):
    W, H, u = 1320, 2868, 1.0
    s = Sheet(kit, style, (W, H), N, u)
    flip = mirror(style)
    X = (lambda x: W - x) if flip else (lambda x: x)
    R = (lambda r: -r) if flip else (lambda r: r)
    owl_x = [250, 1070, 250, 1070, 250, 1070, 250, 1070, 250, 1070]
    stops = [(i, X(x)) for i, x in enumerate(owl_x)]
    tour(s, stops, 2790, u)
    for i, st in enumerate(IPHONE):
        s.head(i, st["head"], 200, 156)
        lay, cap = st["lay"], st["cap"] if style == "c" else None
        tilt = R(-3 if i % 2 == 0 else 3)
        if lay == "single":
            s.piece(st["main"], i, X(660), 1520, 1080, 1660 if style != "c" else 1480, tilt, cap)
        elif lay == "note":
            s.piece(st["main"], i, X(660), 1360, 1060, 1300 if style != "c" else 1160, tilt, cap)
            s.piece(st["acc"], i, X(690), 2260, 1000, 360, -tilt, deco=False)
        elif lay == "two":
            s.piece(st["main"], i, X(650), 1140, 1100, 980 if style != "c" else 860, tilt, cap)
            s.piece(st["acc"], i, X(680), 2060, 1020, 640, -tilt, None, deco=style != "c")
        elif lay == "income":
            s.piece(st["main"], i, X(650), 880, 1100, 380, tilt, None, deco=False)
            s.piece(st["acc"], i, X(670), 1700, 1080, 900 if style != "c" else 780, -tilt, cap)
        elif lay == "widgets":
            s.piece("widget-plans", i, X(600), 1240, 940, 980, tilt, cap)
            s.piece("widget-nvda", i, X(330), 2100, 430, 430, R(-7), deco=False)
            s.piece("watch", i, X(920), 2150, 520, 760, R(8), deco=False)
        # Dippy on his stop, saying his line beside him.
        left = owl_x[i] < W / 2
        ox = X(owl_x[i])
        s.owl(st["pose"], i, ox, 2800, 380, flip=(not left) != flip)
        bx = X(owl_x[i] + (520 if left else -520))
        s.say(st["say"], i, bx, 2560, "left" if (left != flip) else "right", 68)
    deco_iphone(s, W, X)
    return s.images()


def deco_iphone(s, W, X):
    d = ImageDraw.Draw(s.c)
    if s.style == "a":
        # Hand-drawn arrows that hop over each cut, from one page into the next.
        for i in range(N - 1):
            y = 600 + (i % 3) * 18
            x0, x1 = s.g(i, W - 170), s.g(i + 1, 170)
            mid = ((x0 + x1) / 2, y - 70)
            path = smooth([(x0, y), mid, (x1, y + 10)], 20)
            d.line(path, fill=NAVY + (200,), width=9, joint="curve")
            (ax, ay), (bx, by) = path[-4], path[-1]
            a = math.atan2(by - ay, bx - ax)
            for da in (2.5, -2.5):
                d.line([(bx, by), (bx + 40 * math.cos(a + da), by + 40 * math.sin(a + da))], fill=NAVY + (200,), width=9)
    elif s.style == "b":
        for i in range(N):
            star(d, s.g(i, X(1180)), 640, 30, AMBER + (255,), 6)
    else:
        # Striped tape over every cut near the top, as if the pages were taped together.
        cols = [MINT, AMBER, CORAL, BLUE]
        for i in range(N - 1):
            t = tape(340, 90, cols[i % 4], 200, stripes=(255, 255, 255))
            s.put(t, i, W, 640, [-8, 6, -4, 9][i % 4], shadow=0.15)


# MARK: - Mac

def mac(kit, style):
    W, H, u = 2880, 1800, 1.0
    s = Sheet(kit, style, (W, H), N, u)
    owl_x = [360, 2520] * 5
    stops = [(i, x) for i, x in enumerate(owl_x)]
    tour(s, stops, 1720, 0.8)
    for i, st in enumerate(MAC):
        s.head(i, st["head"], 90, 116)
        left = owl_x[i] < W / 2
        cap = st["head"].replace("*", "").split("\n")[0] if style == "c" else None
        tilt = -2 if i % 2 == 0 else 2
        if st["main"].startswith("mac-"):
            main_x = 1600 if left else 1280
            s.piece(st["main"], i, main_x, 1040, 2000, 1160 if style != "c" else 1000, tilt, cap)
            if st.get("acc"):
                s.piece(st["acc"], i, main_x + (640 if left else -640), 1440, 900, 300, -tilt, deco=False)
        else:
            # Two of the app's cards side by side, the first one bigger.
            a, b = (1230, 2120) if left else (760, 1650)
            s.piece(st["main"], i, a, 1020, 1000, 1040 if style != "c" else 900, tilt, cap)
            if st.get("acc"):
                s.piece(st["acc"], i, b, 1060, 760, 1000, -tilt * 2, deco=style != "c")
        s.owl(st["pose"], i, owl_x[i], 1700, 400, flip=not left)
        s.say(st["say"], i, owl_x[i], 1110, "down", 62)
    if style == "a":
        d = ImageDraw.Draw(s.c)
        for i in range(N - 1):
            path = smooth([(s.g(i, W - 200), 420), (s.g(i, W) + 0, 350), (s.g(i + 1, 200), 420)], 20)
            d.line(path, fill=NAVY + (200,), width=9, joint="curve")
    elif style == "c":
        cols = [MINT, AMBER, CORAL, BLUE]
        for i in range(N - 1):
            s.put(tape(380, 90, cols[i % 4], 200, stripes=(255, 255, 255)), i, W, 420, [-8, 6, -4, 9][i % 4], shadow=0.15)
    return s.images()


# MARK: - iPhone Duo (inner display, portrait)

def duo(kit, style):
    W, H, u = 2007, 2853, 1.3
    s = Sheet(kit, style, (W, H), N, u)
    owl_x = [330, 1680] * 5
    stops = [(i, x) for i, x in enumerate(owl_x)]
    tour(s, stops, 2770, 1.1)
    for i, st in enumerate(DUO):
        s.head(i, st["head"], 210, 168)
        cap = None
        if style == "c":
            cap = {"duo-inner": "unfolded", "duo-outer": "outer screen", "desk": "desk mode"}.get(
                next((k for k in ("duo-inner", "duo-outer", "desk") if st["main"].startswith(k)), ""), "")
        tilt = -3 if i % 2 == 0 else 3
        key = st["main"]
        if key.startswith("desk"):
            s.piece(key, i, W / 2, 1400, 1800, 1300, tilt, cap)
        elif key.startswith("duo-"):
            s.piece(key, i, W / 2 + (90 if i % 2 == 0 else -90), 1480, 1400, 1500 if style != "c" else 1340, tilt, cap)
        else:
            s.piece(key, i, W / 2 - 360, 1420, 1000, 1450, tilt, cap)
        if st.get("acc"):
            if st["acc"] == "duo-tent":
                s.piece("duo-tent", i, W / 2 - 380, 2330, 900, 560, 0, deco=False)
            else:
                s.piece(st["acc"], i, W / 2 + 520, 1900, 820, 1000, -tilt * 2, deco=False)
        left = owl_x[i] < W / 2
        s.owl(st["pose"], i, owl_x[i], 2780, 470, flip=not left)
        s.say(st["say"], i, owl_x[i] + (680 if left else -680), 2520, "left" if left else "right", 84)
    if style == "c":
        cols = [MINT, AMBER, CORAL, BLUE]
        for i in range(N - 1):
            s.put(tape(460, 120, cols[i % 4], 200, stripes=(255, 255, 255)), i, W, 760, [-8, 6, -4, 9][i % 4], shadow=0.15)
    return s.images()


# MARK: - Watch: the app's own screens, with the clock set to Apple's 10:09

def watch(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    font = None
    for path in ("/System/Library/Fonts/SFCompactRounded.ttf", "/System/Library/Fonts/SFCompact.ttf"):
        if Path(path).exists():
            font = path
            break
    for n, name in enumerate(["today", "plans", "nvda", "watchlist"], 1):
        im = Image.open(raw / "watch" / f"{name}.png").convert("RGB")
        a = np.asarray(im).astype(int)
        # The clock sits top right; paint over it with the page's own navy and write 10:09 in the system face.
        bg = tuple(int(v) for v in a[10, 200])
        d = ImageDraw.Draw(im)
        d.rectangle((250, 28, 410, 76), fill=bg)
        f = C.font(font, 40, "Semibold") if font else C.font(C.TEXT, 40, "Semibold")
        d.text((388, 54), "10:09", font=f, fill=(255, 255, 255), anchor="rm")
        if name == "today":
            # The simulator's evening shows "Good evening"; at 10:09 Dippy says good morning.
            d.rectangle((112, 132, 330, 172), fill=tuple(int(v) for v in a[150, 360]))
            d.text((119, 152), "Good morning", font=C.font(font or C.TEXT, 32, "Semibold"), fill=(255, 255, 255), anchor="lm")
        im.save(out / f"{n:02d}-{name}.png")


# MARK: - Run

def render(raw, out, styles):
    kit = Kit(raw)
    names = {"a": "A-dippys-scrapbook", "b": "B-field-notes", "c": "C-board-game"}
    for style in styles:
        base = out / names[style]
        for device, make in (("iphone-6.9", iphone), ("mac", mac), ("duo", duo)):
            images = make(kit, style)
            folder = base / device
            folder.mkdir(parents=True, exist_ok=True)
            for n, image in enumerate(images, 1):
                image.save(folder / f"{n:02d}.png")
                if device == "iphone-6.9":
                    small = base / "iphone-6.3"
                    small.mkdir(parents=True, exist_ok=True)
                    image.resize((1206, 2622), Image.LANCZOS).save(small / f"{n:02d}.png")
            strip(images, base / f"{device}-strip.png")
            print("rendered", names[style], device, flush=True)
        watch(raw, base / "watch")


def strip(images, path, h=900, gap=24):
    w = round(images[0].width * h / images[0].height)
    sheet = Image.new("RGB", (len(images) * (w + gap) - gap, h), (255, 255, 255))
    for n, image in enumerate(images):
        t = image.resize((w, h), Image.LANCZOS)
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), radius=round(h * 0.035), fill=255)
        sheet.paste(t, (n * (w + gap), 0), m)
    sheet.save(path)


if __name__ == "__main__":
    render(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3:] or ["a", "b", "c"])
