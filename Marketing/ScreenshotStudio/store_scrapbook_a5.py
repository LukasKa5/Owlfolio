"""Set A, fifth round: one artist.

- Every doodle is drawn in one hand: the same navy outline weight, the app's flat colors, the same simple shapes.
  The trophy, coin, bell, candles, target, pie, magnifier and star all belong together.
- Doodles get a pencil feel (a little grain in the strokes and a soft offset shadow, as if drawn on the page and
  scanned). The app's own screens stay crisp; only the hand-drawn layer is sketchy.
- Lines, footprints and loop arrows start under a card and come out into the next image.
- Two to four extras per image, balanced: one on each side, or a single one up top. Never two on one side and none
  on the other.

Run (from Marketing/ScreenshotStudio):  python3 store_scrapbook_a5.py Raw ../AppStore/Scrapbook
"""

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import compose as C
import store_floating as F
import store_scrapbook as S
import store_scrapbook_a2 as A
import store_scrapbook_a3 as B
import store_scrapbook_a4 as D

NAVY, GREEN, MINT, AMBER = B.NAVY, B.GREEN, B.MINT, B.AMBER
RED = (230, 70, 80)
WHITE = (255, 255, 255)
N = A.N
# The watch stands on its own, cut out at its real edge, without a white sticker rim.
A.NO_STICKER.add("watch")


# MARK: - The pencil pass

def pencil(layer, u, seed=3):
    """Grain in the strokes, and a soft shadow offset down and right, like a drawing on paper."""
    alpha = np.asarray(layer.getchannel("A"), dtype=np.uint16)
    rng = np.random.default_rng(seed)
    grain = rng.integers(205, 256, size=alpha.shape, dtype=np.uint16)
    layer = layer.copy()
    layer.putalpha(Image.fromarray((alpha * grain // 255).astype(np.uint8)))
    shade = layer.getchannel("A").filter(ImageFilter.GaussianBlur(5 * u)).point(lambda v: v * 30 // 100)
    shadow = Image.new("RGBA", layer.size, NAVY + (0,))
    shadow.putalpha(shade)
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    out.alpha_composite(shadow, (round(7 * u), round(10 * u)))
    out.alpha_composite(layer)
    return out


class Sheet(D.Sheet):
    def __init__(self, kit, size, unit, seed, top_band):
        super().__init__(kit, size, unit, seed)
        self.top_band = top_band

    def doodles(self, draw):
        """Draws onto a layer of its own, then lays it on the page with the pencil pass."""
        base = self.c
        self.c = Image.new("RGBA", base.size, (0, 0, 0, 0))
        draw()
        layer = self.c
        self.c = base
        self.c.alpha_composite(pencil(layer, self.u))

    def spot_on(self, i, r, spread, side):
        """A free place on one side of image i: L, R, T (up top), TL, TR."""
        u, W = self.u, self.W
        edge = 40 * u
        x0, x1 = edge + r, W - edge - r
        y0, y1 = edge + r, self.H - edge - r
        if side and "L" in side: x1 = min(x1, W * 0.42)
        if side and "R" in side: x0 = max(x0, W * 0.58)
        if side and "T" in side: y1 = min(y1, self.top_band)
        if side and "B" in side: y0 = max(y0, self.H * 0.62)
        best = []
        for gx in range(round(x0), round(x1) + 1, 24):
            for y in range(round(y0), round(y1) + 1, 24):
                x = self.g(i, gx)
                if not self.free(x, y, r, 26 * u):
                    continue
                near = min([math.dist((x, y), m) for m in self.marks] + [9e9])
                if near < spread:
                    continue
                room = min([max(a - x, x - c, b - y, y - d) for a, b, c, d in self.taken] + [9e9])
                best.append((min(room, near / 2, 400 * u) + self.rng.uniform(0, 60 * u), x, y))
        if not best:
            return None
        best.sort(reverse=True)
        _, x, y = best[self.rng.randrange(min(3, len(best)))]
        self.marks.append((x, y))
        self.block(x - r, y - r, x + r, y + r)
        return x, y


# MARK: - One artist's icons

def silhouette(s, x, y, r, shape, extra=None, rot=0, fill=AMBER):
    """A shape filled once and outlined once, all the way round, so it reads simple: no inner lines."""
    size = round(r * 2.8)
    mask = D.smooth_layer((size, size), lambda d, k: shape(d, k, (255, 255, 255, 255))).getchannel("A")
    w = max(3, round(r * 0.09)) | 1
    edge = mask.filter(ImageFilter.MaxFilter(w)).filter(ImageFilter.GaussianBlur(0.6))
    img = Image.new("RGBA", (size, size), NAVY + (0,))
    img.putalpha(edge)
    body = Image.new("RGBA", (size, size), fill + (0,))
    body.putalpha(mask)
    img.alpha_composite(body)
    if extra:
        img.alpha_composite(D.smooth_layer((size, size), extra))
    s.put(img, x, y, rot, shadow=0)


def trophy(s, x, y, r, rot=0):
    def shape(d, k, c):
        R = r * k
        cx = cy = r * 2.8 * k / 2
        for side in (-1, 1):
            hx = cx + side * R * 0.62
            d.arc((hx - R * 0.34, cy - R * 0.66, hx + R * 0.34, cy + R * 0.04), 270 if side > 0 else 90, 90 if side > 0 else 270, fill=c, width=round(R * 0.16))
        d.chord((cx - R * 0.7, cy - R * 1.2, cx + R * 0.7, cy + R * 0.32), 0, 180, fill=c)
        d.rectangle((cx - R * 0.7, cy - R * 0.6, cx + R * 0.7, cy - R * 0.44), fill=c)
        d.rectangle((cx - R * 0.13, cy + R * 0.25, cx + R * 0.13, cy + R * 0.62), fill=c)
        d.rounded_rectangle((cx - R * 0.52, cy + R * 0.58, cx + R * 0.52, cy + R * 0.82), radius=round(R * 0.1), fill=c)

    def shine(d, k):
        R = r * k
        cx = cy = r * 2.8 * k / 2
        d.arc((cx - R * 0.5, cy - R * 0.9, cx + R * 0.2, cy + R * 0.15), 120, 175, fill=(255, 240, 200, 255), width=round(R * 0.09))

    silhouette(s, x, y, r, shape, shine, rot)


def bell(s, x, y, r, rot=0):
    """The website's bell: a round dome flaring to a wide mouth, a clapper under it, ring marks either side."""
    size = r * 2.8

    def P(k, px, py):
        # The website draws it in a 120-unit box; this maps that box onto the icon.
        return (size * k * (0.5 + (px - 60) / 120 * 0.82), size * k * (0.5 + (py - 58) / 120 * 0.82))

    def shape(d, k, c):
        dome = [P(k, 60 + 20 * math.cos(math.radians(a)), 36 + 20 * math.sin(math.radians(a))) for a in range(180, 361, 6)]
        d.polygon(dome + [P(k, 80, 50), P(k, 94, 76), P(k, 26, 76), P(k, 40, 50)], fill=c)
        cx, cy = P(k, 60, 82)
        rr = size * k * 8 / 120 * 0.82
        d.pieslice((cx - rr, cy - rr, cx + rr, cy + rr), 0, 180, fill=c)

    def extra(d, k):
        for side in (-1, 1):
            pts = [P(k, 60 + side * 44, 40), P(k, 60 + side * 50, 56), P(k, 60 + side * 44, 72)]
            line = [(pts[0][0] + (pts[2][0] - pts[0][0]) * t + (pts[1][0] - (pts[0][0] + pts[2][0]) / 2) * 4 * t * (1 - t),
                     pts[0][1] + (pts[2][1] - pts[0][1]) * t) for t in [j / 16 for j in range(17)]]
            d.line(line, fill=NAVY + (255,), width=round(size * k * 0.085), joint="curve")
            d.line(line, fill=AMBER + (255,), width=round(size * k * 0.045), joint="curve")
        shine = [P(k, 60 + 13 * math.cos(math.radians(a)), 38 + 13 * math.sin(math.radians(a))) for a in range(200, 251, 5)]
        d.line(shine, fill=(255, 240, 200, 255), width=round(size * k * 0.035), joint="curve")

    silhouette(s, x, y, r, shape, extra, rot)


def icon(s, x, y, r, kind, rot=0):
    """The website's own icon, rendered from the same SVG, so the images and the site match 1:1."""
    import icons
    s.put(icons.render(kind, round(r * 2.3)), x, y, rot, shadow=0)


def _old_icon(s, x, y, r, kind, rot=0):
    if kind == "trophy":
        return trophy(s, x, y, r, rot)
    if kind == "bell":
        return bell(s, x, y, r, rot)
    """Every icon in one hand: a navy outline of one weight, flat app colors, simple shapes."""
    size = round(r * 2.8)

    def draw(d, k):
        R = r * k
        cx = cy = size * k / 2
        lw = round(R * 0.13)
        o = NAVY + (255,)
        if kind == "bell":
            d.arc((cx - R * 1.15, cy - R * 0.9, cx + R * 1.15, cy + R * 0.9), 205, 235, fill=o, width=lw)
            d.arc((cx - R * 1.15, cy - R * 0.9, cx + R * 1.15, cy + R * 0.9), 305, 335, fill=o, width=lw)
            d.ellipse((cx - R * 0.18, cy + R * 0.48, cx + R * 0.18, cy + R * 0.84), fill=o)
            # A real bell: a round crown flaring out to a wide mouth.
            body = [(cx - R * 0.42, cy - R * 0.45), (cx - R * 0.5, cy), (cx - R * 0.78, cy + R * 0.45),
                    (cx + R * 0.78, cy + R * 0.45), (cx + R * 0.5, cy), (cx + R * 0.42, cy - R * 0.45)]
            d.polygon(body, fill=AMBER + (255,), outline=o, width=lw)
            d.pieslice((cx - R * 0.42, cy - R * 0.88, cx + R * 0.42, cy - R * 0.02), 180, 360, fill=AMBER + (255,), outline=o, width=lw)
            d.rectangle((cx - R * 0.42 + lw, cy - R * 0.47, cx + R * 0.42 - lw, cy - R * 0.4), fill=AMBER + (255,))
            d.rounded_rectangle((cx - R * 0.86, cy + R * 0.4, cx + R * 0.86, cy + R * 0.62), radius=round(R * 0.11), fill=AMBER + (255,), outline=o, width=lw)
            d.ellipse((cx - R * 0.12, cy - R * 1.02, cx + R * 0.12, cy - R * 0.78), fill=o)
        elif kind == "candles":
            for n, (dy, h, col) in enumerate([(0.15, 0.9, GREEN), (-0.05, 1.2, RED), (-0.25, 1.3, GREEN)]):
                x = cx + (n - 1) * R * 0.62
                top = cy + dy * R - h * R / 2
                d.line([(x, top - R * 0.22), (x, top + h * R + R * 0.22)], fill=o, width=lw)
                d.rounded_rectangle((x - R * 0.2, top, x + R * 0.2, top + h * R), radius=round(R * 0.08), fill=col + (255,), outline=o, width=lw)
        elif kind == "target":
            d.ellipse((cx - R, cy - R, cx + R, cy + R), fill=WHITE + (255,), outline=o, width=lw)
            d.ellipse((cx - R * 0.62, cy - R * 0.62, cx + R * 0.62, cy + R * 0.62), fill=MINT + (255,), outline=o, width=lw)
            d.ellipse((cx - R * 0.22, cy - R * 0.22, cx + R * 0.22, cy + R * 0.22), fill=o)
        elif kind == "zone":
            d.rounded_rectangle((cx - R, cy - R * 0.78, cx + R, cy + R * 0.78), radius=round(R * 0.22), fill=WHITE + (255,), outline=o, width=lw)
            d.rectangle((cx - R * 0.86, cy + R * 0.06, cx + R * 0.86, cy + R * 0.4), fill=MINT + (255,))
            pts = [(cx - R * 0.72, cy - R * 0.45), (cx - R * 0.38, cy - R * 0.18), (cx - R * 0.12, cy - R * 0.38),
                   (cx + R * 0.18, cy + R * 0.25), (cx + R * 0.48, cy - R * 0.05), (cx + R * 0.72, cy - R * 0.48)]
            d.line(pts, fill=o, width=lw, joint="curve")
            d.ellipse((cx + R * 0.18 - R * 0.13, cy + R * 0.25 - R * 0.13, cx + R * 0.18 + R * 0.13, cy + R * 0.25 + R * 0.13), fill=GREEN + (255,), outline=o, width=round(lw * 0.7))
        elif kind == "pie":
            box = (cx - R, cy - R, cx + R, cy + R)
            d.ellipse(box, fill=MINT + (255,), outline=o, width=lw)
            d.pieslice(box, -90, 75, fill=GREEN + (255,), outline=o, width=lw)
            d.pieslice(box, 75, 165, fill=AMBER + (255,), outline=o, width=lw)
        elif kind == "magnifier":
            a = math.radians(45)
            lx, ly = cx - R * 0.22, cy - R * 0.22
            d.line([(lx + R * 0.6 * math.cos(a), ly + R * 0.6 * math.sin(a)), (lx + R * 1.28 * math.cos(a), ly + R * 1.28 * math.sin(a))], fill=o, width=round(R * 0.3))
            d.ellipse((lx - R * 0.72, ly - R * 0.72, lx + R * 0.72, ly + R * 0.72), fill=WHITE + (255,), outline=o, width=lw)
            d.arc((lx - R * 0.48, ly - R * 0.48, lx + R * 0.48, ly + R * 0.48), 195, 255, fill=MINT + (255,), width=lw)
        elif kind == "trophy":
            for side in (-1, 1):
                hx = cx + side * R * 0.62
                d.arc((hx - R * 0.32, cy - R * 0.62, hx + R * 0.32, cy + R * 0.02), 270 if side > 0 else 90, 90 if side > 0 else 270, fill=o, width=lw)
            d.chord((cx - R * 0.66, cy - R * 1.15, cx + R * 0.66, cy + R * 0.3), 0, 180, fill=AMBER + (255,), outline=o, width=lw)
            d.rounded_rectangle((cx - R * 0.78, cy - R * 0.56, cx + R * 0.78, cy - R * 0.36), radius=round(R * 0.08), fill=AMBER + (255,), outline=o, width=lw)
            d.rectangle((cx - R * 0.12, cy + R * 0.28, cx + R * 0.12, cy + R * 0.58), fill=AMBER + (255,), outline=o, width=lw)
            d.rounded_rectangle((cx - R * 0.5, cy + R * 0.56, cx + R * 0.5, cy + R * 0.8), radius=round(R * 0.08), fill=AMBER + (255,), outline=o, width=lw)
        elif kind == "coin":
            d.ellipse((cx - R, cy - R, cx + R, cy + R), fill=AMBER + (255,), outline=o, width=lw)
            d.ellipse((cx - R * 0.7, cy - R * 0.7, cx + R * 0.7, cy + R * 0.7), outline=o, width=round(lw * 0.6))
            d.text((cx, cy + R * 0.04), "$", font=C.font(C.ROUNDED, R * 0.95, "Heavy"), fill=o, anchor="mm")
        elif kind == "star":
            def star(sx, sy, rr, col):
                # An astroid: four points joined by inward curves, the shape of Apple's sparkle.
                pts = [(sx + rr * math.cos(t) ** 3, sy + rr * 1.12 * math.sin(t) ** 3)
                       for t in [n / 96 * 2 * math.pi for n in range(96)]]
                d.polygon(pts, fill=col + (255,))
                d.line(pts + pts[:2], fill=o, width=round(lw * 0.8), joint="curve")
            star(cx - R * 0.15, cy - R * 0.1, R * 0.95, AMBER)
            star(cx + R * 0.72, cy + R * 0.65, R * 0.38, MINT)

    img = D.smooth_layer((size, size), draw)
    s.put(img, x, y, rot, shadow=0)


def tag(s, x, y, text, color, rot, scale=1.0):
    """A price tag in the same hand: the color, a navy outline, white type."""
    u = s.u
    u = u * scale
    f = C.font(C.ROUNDED, 56 * u, "Heavy")
    probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    w, h = round(probe.textlength(text, font=f) + 70 * u), round(92 * u)

    def draw(d, k):
        d.rounded_rectangle((3 * k, 3 * k, (w - 3) * k, (h - 3) * k), radius=round(h * k / 2), fill=color + (255,), outline=NAVY + (255,), width=round(7 * u * k))
        d.text((w * k / 2, h * k / 2), text, font=C.font(C.ROUNDED, 56 * u * k, "Heavy"), fill=WHITE + (255,), anchor="mm")

    s.put(D.smooth_layer((w, h), draw), x, y, rot, shadow=0)


SIZE = {"zone": 90, "bell": 92, "candles": 100, "target": 82, "pie": 86, "magnifier": 110, "trophy": 100, "coin": 72, "star": 74,
        "walk": 200, "loop": 220, "tag": 120}


# How big the hand-drawn extras are on each device, times their base size, so every image of a device uses the same
# size: one artist, one pen. The Mac's are the biggest, matching its wide canvas.
ICON_K = {"iphone": 1.3, "mac": 1.45, "duo": 1.25}


def sized(s, kind):
    """The radius of an extra on this sheet: its base size, the device's factor, the sheet's unit."""
    return SIZE[kind] * ICON_K[s.device] * s.u


def place(s, i, kinds, spread):
    """Two to four extras, balanced: one per side, or a single one up top. `kind@TR` pins a side."""
    if not kinds:
        return
    sides = {1: ["T"], 2: ["L", "R"], 3: ["T", "L", "R"], 4: ["L", "R", "L", "R"]}[len(kinds)]
    for kind, side in zip(kinds, sides):
        scale, angle = 1.0, None
        if "@" in kind:
            kind, side = kind.split("@")
        if "~" in kind:
            kind, a = kind.split("~")
            angle = float(a)
        if "*" in kind:
            kind, k = kind.split("*")
            scale = float(k)
        base = "tag" if kind.startswith("tag:") else kind
        r = SIZE[base] * s.u * scale * ICON_K[s.device]
        at = s.spot_on(i, r, spread * s.u, side)
        if not at and side:
            # A pinned corner is small: the same piece a little smaller still fits it.
            r *= 0.66
            at = s.spot_on(i, r, spread * s.u, side)
        at = at or s.spot_on(i, r, spread * s.u, None)
        if not at:
            continue
        x, y = at
        if base == "walk":
            D.walk(s, x, y, r)
        elif base == "loop":
            A.loop(s, x - r, y + 70 * s.u, x + r, y + 70 * s.u)
        elif base == "tag":
            text, color = kind[4:].split("|")
            tag(s, x, y, text, {"green": GREEN, "red": RED, "amber": AMBER}[color], s.rng.choice([-7, -4, 5, 8]), scale)
        else:
            icon(s, x, y, r, base, angle if angle is not None else s.rng.choice([-10, -5, 0, 6, 10]))


def owl_print(d, x, y, ang, size, col, side=1):
    """Dippy's foot as a track: three thick, rounded toes fanning forward and the short back toe every owl has,
    from one small heel, in the dark green."""
    col = GREEN + (240,)
    w = max(4, round(size * 0.22))
    for da, length in ((-0.6, 0.9), (0, 1.05), (0.6, 0.9), (math.pi, 0.45)):
        a = ang + da
        tx, ty = x + size * length * math.cos(a), y + size * length * math.sin(a)
        d.line([(x, y), (tx, ty)], fill=col, width=w)
        r = w / 2
        d.ellipse((tx - r, ty - r, tx + r, ty + r), fill=col)
    r = w * 0.62
    d.ellipse((x - r, y - r, x + r, y + r), fill=col)


def owl_steps(s, x0, y0, x1, y1):
    """Dippy's tracks from one image into the next, left foot and right foot in turn."""
    u = s.u
    d = ImageDraw.Draw(s.c)
    ang = math.atan2(y1 - y0, x1 - x0)
    steps = 6
    for k in range(steps):
        t = k / (steps - 1)
        side = 1 if k % 2 else -1
        x = x0 + (x1 - x0) * t - math.sin(ang) * side * 22 * u
        y = y0 + (y1 - y0) * t + math.cos(ang) * side * 22 * u
        owl_print(d, x, y, ang, 50 * u, GREEN + (240,), side)


B.LINKS["footprints"] = owl_steps


def trail(s, points):
    """Dippy's tracks along a curve, steps evenly spaced, toes pointing the way the path goes."""
    u = s.u
    path = S.smooth(points, 60)
    lengths = [0.0]
    for a, b in zip(path, path[1:]):
        lengths.append(lengths[-1] + math.dist(a, b))
    step = 95 * u
    d = ImageDraw.Draw(s.c)
    col = GREEN + (235,)
    n, t = 0, step / 2
    while t < lengths[-1]:
        k = next(j for j, L in enumerate(lengths) if L >= t)
        (ax, ay), (bx, by) = path[max(0, k - 1)], path[k]
        ang = math.atan2(by - ay, bx - ax)
        side = 1 if n % 2 else -1
        x, y = bx - math.sin(ang) * side * 24 * u, by + math.cos(ang) * side * 24 * u
        owl_print(d, x, y, ang, 50 * u, col, side)
        n += 1
        t += step


def under_links(s, plan, reach=330):
    """Lines that start under one image's card and come out into the next."""
    u = s.u
    for seam, item in enumerate(plan):
        name, y = item[0], item[1]
        if not name:
            continue
        end = item[2] if len(item) > 2 else reach
        x = s.W * (seam + 1)
        B.LINKS[name](s, x - reach * u, y, x + end * u, y + (90 * u if name == "rising" else 0))
        s.block(x - 140 * u, y - 170 * u, x + 140 * u, y + 120 * u)


# MARK: - iPhone

def iphone(kit):
    W, H = 1320, 2868
    s = Sheet(kit, (W, H), 1.0, seed=41, top_band=640)
    s.device = "iphone"
    for i, t in enumerate(A.IPHONE_HEADS):
        s.headline(i, t, 200, 156)
    s.doodles(lambda: under_links(s, [(None, 0), (None, 0), (None, 0), ("feather", 2720), (None, 0),
                                      ("footprints", 2790), (None, 0), ("rising", 2620), (None, 0)]))
    g = s.g
    cards = {}
    c = s.piece("portfolio", 0, 640, 1480, 1060, 1400, -3); c.perch("wave", 300, 250)
    cards[1] = s.piece("stock", 1, 660, 1260, 1080, 1180, 3)
    s.piece("note-buy", 1, 660, 2060, 1160, 410, -3)
    cards[2] = s.piece("zone-editor", 2, 660, 1300, 1100, 960, -3); cards[2].perch("look-down-left", 330, 230, flip=True)
    s.piece("plan", 2, 680, 2320, 1000, 700, 3)
    cards[3] = s.piece("odds", 3, 660, 1580, 1100, 1600, 3); cards[3].perch("look-down-left", 280, 250)
    s.force_tape = ("top",)
    s.piece("etf-inside", 4, 640, 1330, 1040, 1200, -3)
    s.piece("overlap", 4, 620, 2290, 860, 580, 3)
    cards[5] = s.piece("matchup", 5, 660, 1500, 1100, 1440, -3); cards[5].perch("blush", 320, 250)
    s.piece("income", 6, 640, 900, 1100, 400, 3)
    s.piece("positions", 6, 660, 1680, 1100, 940, -3)
    s.owl_at("wink", g(6, 580), 2830, 360)
    c = s.piece("scanner", 7, 650, 1420, 1100, 1260, 3); c.perch("look-down-left", 320, 250)
    cards[8] = s.piece("fear", 8, 650, 1380, 1100, 1260, -3)
    # Under the Fear & Greed card, looking up at it, where the arrow from 08 points (its head stops short of him).
    s.owl_at("look-up", g(8, 600), 2640, 340)
    c = s.piece("widget-plans", 9, 620, 1290, 980, 1000, -3); c.perch("wink", 250, 240)
    s.piece("widget-nvda", 9, 330, 2230, 450, 450, -6)
    s.piece("watch", 9, 920, 2260, 540, 780, 7, tape=False)
    plan = [
        ["coin@TL", "candles*1.35@TR"],
        ["bell*1.5@TR", "star@BL"],
        ["zone@TR"],
        ["star*1.45@TL", "candles*1.4@BR"],
        ["pie@TL", "magnifier@TR"],
        ["trophy@TL", "tag:+1.6 pts|green@BR"],
        ["star*1.45@TR", "tag:$43/mo|amber@BL"],
        ["candles*1.4@TL", "tag:−50%|red*1.35@BR"],
        ["bell~-22@TL"],
        ["star@TL", "coin@BL"],
    ]

    def draw():
        D.ring(cards[2], 0.165, 0.5, 0.975, 0.685)
        D.ring(cards[3], 0.022, 0.645, 0.505, 0.805)
        D.ring(cards[5], 0.022, 0.232, 0.505, 0.405)
        # Around the gauge and its score, on the whole card with its month of mood bars.
        D.ring(cards[8], 0.035, 0.19, 0.6, 0.362)
        # Each one placed by hand: image, kind, x, y, radius, angle.
        spots = [
            (0, "coin", 140, 150, 72, -8), (0, "candles", 660, 2560, 150, 0),
            (1, "bell", 1160, 165, 135, 10), (1, "star", 190, 2690, 80, 0),
            (2, "zone", 1180, 150, 95, 6),
            (3, "star", 125, 110, 82, 0), (3, "candles", 175, 2640, 135, 0),
            (4, "pie", 140, 150, 86, 0), (4, "magnifier", 1195, 400, 100, 0),
            (5, "trophy", 290, 190, 128, -14),
            (6, "star", 1180, 160, 110, 0),
            (8, "bell", 165, 165, 100, -24),
            (9, "star", 1210, 105, 66, 0), (9, "coin", 220, 2720, 72, 8),
        ]
        for i, kind, x, y, _r, rot in spots:
            icon(s, s.g(i, x), y, sized(s, kind), kind, rot)
        # Every dotted arrow ends with its head just touching what it points at, never running into it: from 02 to
        # the left edge of 03's plan card, and from 05 to the +1.6 pts tag in 06.
        A.loop(s, s.g(1, 930), 2560, s.g(2, 168), 2500)
        A.loop(s, s.g(4, 1080), 2700, s.g(5, 360), 2640)
        tag(s, s.g(5, 610), 2640, "+1.6 pts", GREEN, 10, 1.35)
        tag(s, s.g(6, 1040), 2690, "$43/mo", AMBER, 5, 1.35)
        tag(s, s.g(7, 330), 2620, "−50%", RED, 7, 1.35)

    s.doodles(draw)
    return s.images()


# MARK: - Mac

MAC = list(A.MAC)
# Finding dips, then what buying every one of them would have made: the dip card instead of a stock's price.
MAC[7] = ("Find the\n*biggest dips.*", "scanner", "backtest", "look-down-left")
MAC[9] = ("Widgets on your\n*desktop and wrist.*", "widget-portfolio-large", "watch", "wave")


def mac(kit):
    W, H = 2880, 1800
    s = Sheet(kit, (W, H), 1.0, seed=9, top_band=430)
    s.device = "mac"
    for i, (head, *_rest) in enumerate(MAC):
        s.headline(i, head, 90, 116)
    s.doodles(lambda: under_links(s, [("footprints", 1150), (None, 0), ("rising", 900), ("feather", 1600), ("loop", 1200, 150),
                                      ("footprints", 1700), ("loop", 1000), ("rising", 1550), (None, 0)], reach=360))
    rings = []
    for i, (head, main, acc, pose) in enumerate(MAC):
        tilt = -2 if i % 2 == 0 else 2
        if main.startswith("mac-"):
            if i in (0, 2):
                s.force_tape = ("top",)
            c = s.piece(main, i, 1440, 1070, 2200, 1220, tilt)
            if acc:
                s.piece(acc, i, 2280, 1500, 1000, 330, -tilt)
            if i in (1, 2):
                # Dippy watching the screen he sits on: looking down and in, toward the window.
                c.perch("look-down-left", (-1 if i % 2 == 0 else 1) * (c.w / 2 - 220), 230, flip=i % 2 == 0)
            else:
                c.perch(pose, (-1 if i % 2 == 0 else 1) * (c.w / 2 - 220), 230, flip=i % 2 == 1)
        else:
            a = s.piece(main, i, 820, 1030, 1020, 1300, tilt)
            if acc == "watch":
                s.piece("watch", i, 1900, 1030, 700, 1100, -tilt * 2, tape=False)
            elif acc == "overlap":
                # The overlap card bigger and a little lower, so its numbers read at a glance.
                s.piece(acc, i, 1870, 1160, 1060, 1400, -tilt * 2)
            elif acc:
                s.piece(acc, i, 1900, 1030, 880, 1200, -tilt * 2)
            # Dippy right of the cards, all of him on the canvas.
            ox = 2470 if pose == "wave" else (2330 if i == 5 else 2600)
            if i != 8:
                s.owl_at(pose if pose != "look-down-left" else "look-left", s.g(i, ox), 1740, 400)
            if main == "zone-editor":
                rings.append((a, (0.165, 0.5, 0.975, 0.685)))
    plan = [["star@TL", "candles@TR"], ["bell@TL", "star@TR"], ["zone@TL", "star@TR"], ["pie@TL", "coin@TR"],
            ["trophy@TL", "star@TR"], ["zone@TL", "star@TR"], ["magnifier@TL", "pie@TR"], [],
            [], ["bell~-22@TR"]]

    def draw():
        icon(s, s.g(8, 2450), 1450, sized(s, "candles"), "candles", 0)
        # Placed by hand: the dip tag and candles on 08, the coin and star on 09, the star on 10.
        tag(s, s.g(7, 330), 300, "−50%", RED, 7, 1.5)
        icon(s, s.g(7, 2540), 340, sized(s, "candles"), "candles", 0)
        icon(s, s.g(8, 540), 210, sized(s, "coin"), "coin", 8)
        icon(s, s.g(8, 2470), 360, sized(s, "star"), "star", 0)
        icon(s, s.g(9, 330), 300, sized(s, "star"), "star", 0)
        # From 02 into 03, over the card, pointing at it.
        # The head stops short of the window, like the iPhone's arrows.
        A.loop(s, s.g(1, 2640), 1560, s.g(2, 430), 1500)
        for card, box in rings:
            D.ring(card, *box)
        for i, kinds in enumerate(plan):
            place(s, i, kinds, 500)

    s.doodles(draw)
    return s.images()


# MARK: - iPhone Duo

DUO = list(A.DUO)
DUO[0], DUO[1] = DUO[1], DUO[0]


def duo(kit):
    W, H = 2007, 2853
    s = Sheet(kit, (W, H), 1.3, seed=12, top_band=900)
    s.device = "duo"
    for key in ("duo-inner-home", "duo-inner-odds", "duo-inner-flock"):
        image = Image.open(kit.raw / f"{key}.png").convert("RGB")
        kit.cache[key] = F.rounded(image.crop((0, 0, image.width, round(image.height * 0.86))), 96)
    for i, (head, *_rest) in enumerate(DUO):
        s.headline(i, head, 210, 168)
    s.doodles(lambda: under_links(s, [(None, 0), (None, 0), ("rising", 1500, 150), ("feather", 2650), ("loop", 2640),
                                      ("footprints", 2750), ("loop", 1600), ("rising", 2600), (None, 0)], reach=300))
    for i, (head, main, acc, pose) in enumerate(DUO):
        tilt = -3 if i % 2 == 0 else 3
        left = i % 2 == 0
        if main.startswith("desk"):
            if i in (0, 4, 6):
                s.force_tape = ("top",)
            c = s.piece(main, i, W / 2, 1300 if acc else 1640, 1820, 1240, tilt)
            if acc == "duo-tent":
                # The standing Duo on its own, no shadow under it.
                tent = S.fit(kit.get("duo-tent"), 1200, 760)
                alpha = np.asarray(tent.getchannel("A")).copy()
                alpha[alpha < 205] = 0
                tent.putalpha(Image.fromarray(alpha))
                s.put(tent, s.g(i, W / 2 + 300), 2320, 0, shadow=0)
                s.block(s.g(i, W / 2 + 300) - 600, 2320 - 380, s.g(i, W / 2 + 300) + 600, 2320 + 380)
                s.owl_at(pose, s.g(i, 420), 2800, 440)
            else:
                c.perch(pose, (-1 if left else 1) * (c.w / 2 - 260), 300, flip=not left)
        elif main.startswith("duo-"):
            c = s.piece(main, i, W / 2, 1700, 1500, 1420, tilt)
            if i in (3, 8):
                # Dippy looking down at the screen he sits on.
                c.perch("look-down-left", (1 if left else -1) * (c.w / 2 - 230), 280, flip=left)
            else:
                c.perch(pose, (1 if left else -1) * (c.w / 2 - 230), 280, flip=left)
        else:
            s.piece(main, i, W / 2 - 300, 1380, 1050, 1350, tilt)
            if acc:
                s.piece(acc, i, W / 2 + 420, 2330, 900, 600, -tilt)
            s.owl_at(pose, s.g(i, 420), 2810, 400)
    # No bell on 01: its stand-up desk picture says enough.
    plan = [[], ["star@TR"], ["bell@TL", "star@TR"], ["star@TR"], ["trophy@TR"],
            ["pie@TL"], ["star@TL"], ["zone@TL"], ["star@TL", "bell@TR"], ["pie@TR"]]
    def draw():
        # From Dippy beside the stand in 01 along the bottom into 02, and from 09 into 10 the same way: one gentle,
        # level curve each, steps evenly spaced.
        trail(s, [(s.g(0, 1450), 2740), (s.g(0, 1850), 2775), (s.g(1, 150), 2775), (s.g(1, 520), 2735)])
        trail(s, [(s.g(8, 1450), 2700), (s.g(8, 1850), 2760), (s.g(9, 100), 2770), (s.g(9, 200), 2760)])
        icon(s, s.g(3, 270), 250, sized(s, "magnifier") * 0.8, "magnifier", 0)
        # Under and right of "does", the headline's last word.
        icon(s, s.g(5, 1790), 560, sized(s, "coin"), "coin", 8)
        # Under "desk", the headline's last word.
        icon(s, s.g(6, 1470), 760, sized(s, "candles"), "candles", 0)
        # From 02 into 03, over the card, pointing at it.
        A.loop(s, s.g(1, 1800), 2360, s.g(2, 458), 2282)
        for i, kinds in enumerate(plan):
            place(s, i, kinds, 520)

    s.doodles(draw)
    return s.images()


def render(raw, out):
    D.render.__globals__["iphone"] = iphone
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
