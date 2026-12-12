"""Set A, third round. What changed from round 2 (the user's notes):

- Dippy sits ON the cards: his feet on the card's top edge, worked out from the card's real tilt, or stands on the
  ground looking at the feature. Never floating, never two of him in one image.
- Footprints walk left to right. Dippy never flies across a cut; the price line has no glow and no zone.
- No tape strip that holds nothing; links: footprints, paper plane, sparkles, feather (twice: the user's favourite),
  loop arrow, a plain price line, a hand-drawn arrow.
- A few doodles inside the images too (a hand-drawn circle, an underline, sparkles), never more than one per image.
- 03 is "Set your buy & sell zones" with the zone editor itself (the chart with its two price handles).
- ETF cards lie flat and whole, nothing hanging off an edge. The overlap compares VWCE with VOO.
- Mac: one Dippy, looking at the feature; cards side by side with room; window slides fill the canvas.
- Duo: inner screens without the tab bar.
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import compose as C
import store_floating as F
import store_scrapbook as S
import store_scrapbook_a2 as A

NAVY, GREEN, MINT, AMBER = A.NAVY, A.GREEN, A.MINT, A.AMBER
N = A.N


class Sheet(A.Sheet):
    def piece(self, key, i, x, y, w, h, rot=0, tape=True):
        image = S.fit(self.kit.get(key), w, h)
        if key not in A.NO_STICKER:
            image = S.sticker(image, round(20 * self.u))
        w0, h0 = image.size
        self.put(image, self.g(i, x), y, rot)
        if tape and key not in A.NO_STICKER:
            self.tape(i, x, y, w0, h0, rot)
        return Card(self, i, x, y, w0, h0, rot)

    def owl_at(self, pose, gx, bottom, h, flip=False):
        # The render waves its own left wing; mirrored it would wave the right. Open wings are retired.
        if pose == "wave":
            flip = False
        if pose in ("wings", "surprise"):
            pose = "look-up"
        o = self.kit.owl(pose, round(h))
        if flip:
            o = o.transpose(Image.FLIP_LEFT_RIGHT)
        C.shadowed(self.c, o, gx - o.width / 2, bottom - o.height, blur=round(18 * self.u), offset=round(10 * self.u), opacity=55)


class Card:
    """A placed card, so Dippy can sit exactly on its top edge."""

    def __init__(self, s, i, x, y, w, h, rot):
        self.s, self.i, self.x, self.y, self.w, self.h, self.rot = s, i, x, y, w, h, rot

    def top_at(self, dx):
        # PIL turns counter-clockwise: a positive tilt lifts the right side.
        a = math.radians(self.rot)
        return self.y - self.h / 2 * math.cos(a) - dx * math.sin(a)

    def point(self, fx, fy):
        """Where a spot on the card (fractions of its width and height) lands on the canvas, tilt included."""
        a = math.radians(self.rot)
        dx, dy = (fx - 0.5) * self.w, (fy - 0.5) * self.h
        return (self.s.g(self.i, self.x) + dx * math.cos(a) + dy * math.sin(a), self.y - dx * math.sin(a) + dy * math.cos(a))

    def ring(self, fx, fy, fw, fh, color=AMBER):
        """The hand-drawn circle, exactly around a feature on this card."""
        x, y = self.point(fx, fy)
        circle(self.s, None, x, y, fw * self.w, fh * self.h, color)

    def perch(self, pose, dx, height, flip=False):
        """Dippy sitting on the top edge, `dx` from the card's centre: his feet a hair into the card."""
        s = self.s
        s.owl_at(pose, s.g(self.i, self.x + dx), self.top_at(dx) + height * 0.05, height, flip)


# MARK: - Links without glow, flying or idle tape

def footprints(s, x0, y0, x1, y1):
    """Dippy's tracks walking left to right: a round heel pad with three toe pads ahead of it, so each print reads
    like a foot stepping on, not like an arrow."""
    u = s.u
    steps = 6
    ang = math.atan2(y1 - y0, x1 - x0)
    layer = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    col = GREEN + (235,)
    for k in range(steps):
        t = k / (steps - 1)
        side = 1 if k % 2 else -1
        x = x0 + (x1 - x0) * t - math.sin(ang) * side * 26 * u
        y = y0 + (y1 - y0) * t + math.cos(ang) * side * 26 * u
        r = 15 * u
        d.ellipse((x - r * 1.1, y - r, x + r * 1.1, y + r), fill=col)
        for da in (-0.75, 0, 0.75):
            a = ang + da
            tx, ty = x + 30 * u * math.cos(a), y + 30 * u * math.sin(a)
            rt = 8 * u
            d.ellipse((tx - rt, ty - rt, tx + rt, ty + rt), fill=col)
    s.c.alpha_composite(layer)


def priceline(s, x0, y0, x1, y1):
    """A plain price line in the app's green: dips, recovers, ends in its dot. No glow, no zone."""
    u = s.u
    pts = []
    for k in range(61):
        t = k / 60
        pts.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + 120 * u * math.exp(-((t - 0.45) / 0.16) ** 2) + 14 * u * math.sin(t * 40)))
    d = ImageDraw.Draw(s.c)
    d.line(pts, fill=GREEN + (255,), width=round(10 * u), joint="curve")
    ex, ey = pts[-1]
    r = 16 * u
    d.ellipse((ex - r, ey - r, ex + r, ey + r), fill=(255, 255, 255), outline=GREEN, width=round(7 * u))


def rising(s, x0, y0, x1, y1):
    """A hand-drawn trend: a small dip, then up and up, ending in an arrowhead. The market recovering, in one stroke."""
    u = s.u
    pts = [(x0, y0), (x0 + (x1 - x0) * 0.25, y0 + 40 * u), (x0 + (x1 - x0) * 0.45, y0 - 30 * u), (x0 + (x1 - x0) * 0.6, y0 - 5 * u),
           (x1, y1 - 170 * u)]
    path = S.smooth(pts, 24)
    d = ImageDraw.Draw(s.c)
    d.line(path, fill=GREEN + (255,), width=round(11 * u), joint="curve")
    (ax, ay), (bx, by) = path[-4], path[-1]
    a = math.atan2(by - ay, bx - ax)
    for da in (2.6, -2.6):
        d.line([(bx, by), (bx + 46 * u * math.cos(a + da), by + 46 * u * math.sin(a + da))], fill=GREEN + (255,), width=round(11 * u))


def bells(s, x0, y0, x1, y1):
    """Alerts ringing their way over: three small bells with ring marks, rising as they go."""
    for k, t in enumerate((0.1, 0.5, 0.9)):
        x = (x0 + (x1 - x0) * t - s.W * 0) 
        bell(s, None, x, y0 + (y1 - y0) * t - 50 * s.u * math.sin(t * math.pi), 34 + 8 * k, rot=[-14, 8, -6][k])


LINKS = {"rising": rising, "bells": bells, "footprints": footprints, "plane": A.plane, "sparkles": A.sparkles, "feather": A.feather, "loop": A.loop,
         "priceline": priceline, "arrow": A.arrow}


def link(s, name, seam, y0, y1=None, reach=230):
    x = s.W * (seam + 1)
    LINKS[name](s, x - reach * s.u, y0, x + reach * s.u, y1 if y1 is not None else y0)


# MARK: - Doodles inside an image, one at most

def circle(s, i, x, y, w, h, color=AMBER):
    """A hand-drawn ring around something that matters, like a highlighter circle on paper."""
    d = ImageDraw.Draw(s.c)
    pts = []
    for k in range(80):
        t = k / 79 * 2 * math.pi * 1.08
        wob = 1 + 0.03 * math.sin(t * 3)
        pts.append((_gx(s, i, x) + w / 2 * wob * math.cos(t), y + h / 2 * wob * math.sin(t) - k * 0.15))
    d.line(pts, fill=color + (255,), width=round(9 * s.u), joint="curve")


def underline(s, i, x0, x1, y, color=AMBER):
    d = ImageDraw.Draw(s.c)
    pts = [(s.g(i, x0 + (x1 - x0) * t / 30), y + 8 * math.sin(t / 30 * math.pi * 2.2) * s.u) for t in range(31)]
    d.line(pts, fill=color + (255,), width=round(10 * s.u), joint="curve")


def _gx(s, i, x):
    return x if i is None else s.g(i, x)


def bell(s, i, x, y, r, color=AMBER, rot=0):
    """The app's alert bell, hand-drawn, with two ring marks."""
    u = s.u
    size = round(r * 3.4 * u)
    b = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(b)
    c = size / 2
    rr = r * u
    w = round(6 * u)
    d.pieslice((c - rr, c - rr * 1.1, c + rr, c + rr * 0.9), 180, 360, outline=NAVY + (255,), fill=color + (255,), width=w)
    d.polygon([(c - rr, c - rr * 0.1), (c - rr * 1.25, c + rr * 0.55), (c + rr * 1.25, c + rr * 0.55), (c + rr, c - rr * 0.1)], fill=color + (255,))
    d.line([(c - rr, c - rr * 0.1), (c - rr * 1.25, c + rr * 0.55), (c + rr * 1.25, c + rr * 0.55), (c + rr, c - rr * 0.1)], fill=NAVY + (255,), width=w)
    d.ellipse((c - rr * 0.28, c + rr * 0.55, c + rr * 0.28, c + rr * 1.0), fill=NAVY + (255,))
    for side in (-1, 1):
        d.arc((c - rr * 1.75, c - rr * 1.5, c + rr * 1.75, c + rr * 1.3), 200 if side < 0 else 310, 230 if side < 0 else 340, fill=NAVY + (255,), width=w)
    s.put(b, _gx(s, i, x), y, rot, shadow=0)


def candles(s, i, x, y, scale=1.0):
    """Three hand-drawn candlesticks, a red one between two greens: the market's own doodle."""
    d = ImageDraw.Draw(s.c)
    u = s.u * scale
    gx = _gx(s, i, x)
    for k, (dy, h, up) in enumerate([(30, 80, True), (0, 110, False), (-40, 130, True)]):
        cx = gx + (k - 1) * 46 * u
        top = y + dy * u - h * u / 2
        col = (GREEN if up else (230, 70, 80)) + (255,)
        d.line([(cx, top - 22 * u), (cx, top + h * u + 22 * u)], fill=NAVY + (255,), width=round(5 * u))
        d.rounded_rectangle((cx - 15 * u, top, cx + 15 * u, top + h * u), radius=round(5 * u), fill=col, outline=NAVY + (255,), width=round(5 * u))


def coins(s, i, x, y, scale=1.0):
    """A little stack of coins with a $ on top: dividends, income."""
    d = ImageDraw.Draw(s.c)
    u = s.u * scale
    gx = _gx(s, i, x)
    for k in range(3):
        cy = y - k * 22 * u
        d.ellipse((gx - 46 * u, cy - 16 * u, gx + 46 * u, cy + 16 * u), fill=AMBER + (255,), outline=NAVY + (255,), width=round(5 * u))
    f = C.font(C.ROUNDED, 30 * u, "Heavy")
    d.text((gx, y - 44 * u), "$", font=f, fill=NAVY, anchor="mm")


def target(s, i, x, y, r=46):
    """A scope with its ring: a price in the crosshairs, the buy zone."""
    d = ImageDraw.Draw(s.c)
    u = s.u
    gx = _gx(s, i, x)
    rr = r * u
    for f in (1, 0.55):
        d.ellipse((gx - rr * f, y - rr * f, gx + rr * f, y + rr * f), outline=GREEN + (255,), width=round(7 * u))
    d.ellipse((gx - 8 * u, y - 8 * u, gx + 8 * u, y + 8 * u), fill=GREEN + (255,))
    for a in range(4):
        ang = a * math.pi / 2
        d.line([(gx + rr * 0.8 * math.cos(ang), y + rr * 0.8 * math.sin(ang)), (gx + rr * 1.3 * math.cos(ang), y + rr * 1.3 * math.sin(ang))],
               fill=GREEN + (255,), width=round(7 * u))


def tag(s, i, x, y, text, color=GREEN, rot=-6, size=46):
    """A small hand-placed price tag: +21.6%, 65%."""
    f = C.font(C.ROUNDED, size * s.u, "Heavy")
    probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    w, h = round(probe.textlength(text, font=f) + size * s.u), round(size * 1.6 * s.u)
    t = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(t)
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=h // 2, fill=color + (255,))
    d.text((w / 2, h / 2), text, font=f, fill=(255, 255, 255), anchor="mm")
    s.put(t, _gx(s, i, x), y, rot, shadow=0.5)


def pie(s, i, x, y, r=56):
    """A small pie chart: what's inside a fund."""
    u = s.u
    gx, rr = _gx(s, i, x), r * u
    d = ImageDraw.Draw(s.c)
    box = (gx - rr, y - rr, gx + rr, y + rr)
    start = -90
    for share, col in ((0.45, GREEN), (0.3, MINT), (0.25, AMBER)):
        d.pieslice(box, start, start + share * 360, fill=col + (255,), outline=NAVY + (255,), width=round(5 * u))
        start += share * 360


def trophy(s, i, x, y, size=60):
    """A little cup: beating the market."""
    u = s.u
    gx, r = _gx(s, i, x), size * u
    d = ImageDraw.Draw(s.c)
    w = round(6 * u)
    d.chord((gx - r, y - r * 1.2, gx + r, y + r * 0.6), 0, 180, fill=AMBER + (255,), outline=NAVY + (255,), width=w)
    d.rectangle((gx - r, y - r * 0.32, gx + r, y - r * 0.3), fill=NAVY + (255,))
    for side in (-1, 1):
        d.arc((gx + side * r * 0.75 - r * 0.45, y - r * 0.3, gx + side * r * 0.75 + r * 0.45, y + r * 0.35), 270 if side > 0 else 90, 90 if side > 0 else 270, fill=NAVY + (255,), width=w)
    d.line([(gx, y + r * 0.3), (gx, y + r * 0.75)], fill=NAVY + (255,), width=w)
    d.rounded_rectangle((gx - r * 0.5, y + r * 0.75, gx + r * 0.5, y + r * 0.95), radius=round(4 * u), fill=NAVY + (255,))


def magnifier(s, i, x, y, size=50, rot=-20):
    """A magnifying glass: looking closer."""
    u = s.u
    gx, r = _gx(s, i, x), size * u
    d = ImageDraw.Draw(s.c)
    w = round(8 * u)
    d.ellipse((gx - r, y - r, gx + r, y + r), fill=(255, 255, 255, 255), outline=NAVY + (255,), width=w)
    a = math.radians(45 + rot)
    d.line([(gx + r * math.cos(a), y + r * math.sin(a)), (gx + r * 2 * math.cos(a), y + r * 2 * math.sin(a))], fill=NAVY + (255,), width=round(14 * u))
    d.arc((gx - r * 0.6, y - r * 0.6, gx + r * 0.6, y + r * 0.6), 200, 260, fill=MINT + (255,), width=round(6 * u))


def spark(s, i, x, y, r, color=AMBER):
    F.sparkle(ImageDraw.Draw(s.c), _gx(s, i, x), y, r * s.u, color + (255,))


# MARK: - iPhone

def iphone(kit):
    W, H = 1320, 2868
    s = Sheet(kit, (W, H), 1.0)
    for i, t in enumerate(A.IPHONE_HEADS):
        s.head(i, t, 200, 156)
    g = s.g
    # 1 · Portfolio: Dippy waving from the card's corner; candles up in the corner, coins at the foot.
    c = s.piece("portfolio", 0, 640, 1500, 1060, 1420, -3)
    c.perch("wave", 300, 250)
    s.piece("widget-portfolio", 0, 700, 2520, 900, 420, 3)
    candles(s, 0, 150, 180, 1.0)
    coins(s, 0, 125, 2640, 0.7)
    # 2 · The dip, without Dippy: the stock with today's move ringed, its alert, and the bell ringing below.
    c = s.piece("stock", 1, 660, 1320, 1080, 1220, 3)
    c.ring(0.2, 0.215, 0.36, 0.085)
    s.piece("note-buy", 1, 660, 2140, 1160, 410, -3)
    bell(s, 1, 660, 2600, 62, rot=-8)
    spark(s, 1, 1190, 170, 46)
    spark(s, 1, 1090, 250, 22, GREEN)
    # 3 · Zones: the whole buy zone card, its two handles ringed, the plan it makes, a scope in the corner.
    c = s.piece("zone-editor", 2, 660, 1330, 1100, 960, -3)
    c.perch("look-down-left", 330, 230, flip=True)
    c.ring(0.66, 0.59, 0.62, 0.2)
    s.piece("plan", 2, 680, 2360, 1000, 720, 3)
    target(s, 2, 150, 180, 54)
    # 4 · Odds: Dippy on top, the 65% ringed, candles at the foot, a spark in the corner.
    c = s.piece("odds", 3, 660, 1620, 1100, 1640, 3)
    c.perch("look-down-left", 280, 260)
    c.ring(0.265, 0.725, 0.47, 0.115)
    candles(s, 3, 1150, 2650, 0.8)
    spark(s, 3, 150, 180, 46)
    # 5 · ETFs: a pie up in the corner, what's inside, the overlap flat beneath it, a magnifier beside it.
    s.piece("etf-inside", 4, 640, 1380, 1040, 1250, -3)
    s.piece("overlap", 4, 600, 2370, 880, 590, 3)
    pie(s, 4, 1180, 180, 62)
    s.owl_at("look-left", g(4, 1185), 2840, 280)
    # 6 · Beat the market: a trophy in the corner, your return ringed, Dippy on the card, the lead tagged.
    c = s.piece("matchup", 5, 660, 1560, 1100, 1480, -3)
    c.perch("blush", 320, 250)
    c.ring(0.27, 0.315, 0.43, 0.1)
    trophy(s, 5, 150, 190, 64)
    tag(s, 5, 980, 2470, "+1.6 pts", rot=-6)
    # 7 · Income: the goal ring, the positions, a coin stack, a tag with the month, Dippy below.
    s.piece("income", 6, 640, 920, 1100, 420, 3)
    s.piece("positions", 6, 660, 1720, 1100, 960, -3)
    s.owl_at("wink", g(6, 660), 2830, 380)
    coins(s, 6, 1130, 2620)
    tag(s, 6, 230, 2560, "$43/mo", color=AMBER, rot=6, size=42)
    # 8 · Biggest dips: a magnifier in the corner, Dippy on the list, the deepest drop tagged, candles below.
    c = s.piece("scanner", 7, 650, 1500, 1100, 1300, 3)
    c.perch("look-down-left", 320, 250)
    magnifier(s, 7, 160, 170, 50)
    tag(s, 7, 260, 2330, "−50%", color=(230, 70, 80), rot=7)
    candles(s, 7, 1100, 2480, 0.85)
    # 9 · The crowd: the card big, who's in it ringed, a bell, Dippy looking up at it.
    c = s.piece("crowd", 8, 650, 1450, 1120, 1300, -3)
    c.ring(0.3, 0.235, 0.52, 0.11)
    s.owl_at("look-up", g(8, 900), 2840, 360)
    bell(s, 8, 300, 2420, 40, rot=10)
    spark(s, 8, 1180, 180, 44, GREEN)
    # 10 · Widgets and the Watch, Dippy on the big widget.
    c = s.piece("widget-plans", 9, 620, 1330, 980, 1020, -3)
    c.perch("wink", 250, 240)
    s.piece("widget-nvda", 9, 330, 2260, 450, 450, -6)
    s.piece("watch", 9, 920, 2290, 540, 780, 7, tape=False)
    spark(s, 9, 1180, 180, 44)
    target(s, 9, 150, 180, 48)
    # Between the images: each a different thing, never on a card or Dippy.
    link(s, "footprints", 0, 2790, 2800)
    link(s, "rising", 1, 2810, 2860)
    link(s, "sparkles", 2, 2800, 2790)
    link(s, "feather", 3, 2780, 2800)
    link(s, "loop", 4, 2460, 2440)
    link(s, "feather", 5, 2720, 2700)
    link(s, "rising", 6, 700, 760)
    link(s, "sparkles", 7, 2700, 2700)
    link(s, "footprints", 8, 2790, 2800)
    return s.images()


# MARK: - Mac

def mac(kit):
    W, H = 2880, 1800
    s = Sheet(kit, (W, H), 1.0)
    for i, (head, main, acc, pose) in enumerate(A.MAC):
        s.head(i, head, 90, 116)
        tilt = -2 if i % 2 == 0 else 2
        if main.startswith("mac-"):
            c = s.piece(main, i, 1440, 1060, 2300, 1260, tilt)
            if acc:
                s.piece(acc, i, 2280, 1500, 1000, 330, -tilt)
            # Dippy on the window's top corner, the side alternating.
            c.perch(pose, (-1 if i % 2 == 0 else 1) * (c.w / 2 - 220), 230, flip=i % 2 == 1)
            corner = [lambda: candles(s, i, 2720, 1500, 0.9), lambda: bell(s, i, 180, 1480, 44),
                      lambda: target(s, i, 2720, 1500, 44), lambda: pie(s, i, 180, 1480, 50),
                      lambda: trophy(s, i, 2720, 1480, 52)][i % 5]
            corner()
            spark(s, i, 180 if i % 2 == 0 else 2700, 160, 34)
        else:
            # Two cards side by side with room between them, Dippy to their right, looking at them.
            a = s.piece(main, i, 820, 1030, 1020, 1300, tilt)
            if acc == "watch":
                s.piece("watch", i, 1900, 1030, 700, 1100, -tilt * 2, tape=False)
            elif acc:
                s.piece(acc, i, 1900, 1030, 880, 1200, -tilt * 2)
            s.owl_at(pose if pose != "look-down-left" else "look-left", s.g(i, 2620), 1740, 400)
            if main == "zone-editor":
                a.ring(0.66, 0.59, 0.62, 0.2)
                target(s, i, 2620, 700, 44)
            elif main == "positions":
                coins(s, i, 2640, 700)
            elif main == "scanner":
                tag(s, i, 2620, 700, "−50%", color=(230, 70, 80), rot=7)
            elif main == "etf-inside":
                pie(s, i, 2620, 700, 52)
            else:
                bell(s, i, 2620, 700, 44, rot=-10)
            magnifier(s, i, 170, 170, 40) if main in ("etf-inside", "scanner") else candles(s, i, 170, 200, 0.7)
    for seam, name in enumerate(["footprints", "rising", "sparkles", "feather", "loop", "feather", "rising", "sparkles", "footprints"]):
        link(s, name, seam, 1700, 1700 if name != "rising" else 1760, 170)
    return s.images()


# MARK: - iPhone Duo

def duo(kit):
    W, H = 2007, 2853
    s = Sheet(kit, (W, H), 1.3)
    # Inner screens end above their tab bar.
    for key in ("duo-inner-home", "duo-inner-odds", "duo-inner-flock"):
        image = Image.open(kit.raw / f"{key}.png").convert("RGB")
        kit.cache[key] = F.rounded(image.crop((0, 0, image.width, round(image.height * 0.86))), 96)
    for i, (head, main, acc, pose) in enumerate(A.DUO):
        s.head(i, head, 210, 168)
        tilt = -3 if i % 2 == 0 else 3
        left = i % 2 == 0
        if main.startswith("desk"):
            c = s.piece(main, i, W / 2, 1300 if acc else 1640, 1820, 1240, tilt)
            if acc == "duo-tent":
                s.piece("duo-tent", i, W / 2 + 300, 2320, 1200, 760, 0)
                s.owl_at(pose, s.g(i, 420), 2800, 440)
            else:
                c.perch(pose, (-1 if left else 1) * (c.w / 2 - 260), 300, flip=not left)
        elif main.startswith("duo-"):
            # Low enough that Dippy, sitting on top, stays clear of the headline.
            c = s.piece(main, i, W / 2, 1700, 1500, 1420, tilt)
            c.perch(pose, (1 if left else -1) * (c.w / 2 - 230), 280, flip=left)
        else:
            s.piece(main, i, W / 2 - 300, 1380, 1050, 1350, tilt)
            if acc:
                s.piece(acc, i, W / 2 + 420, 2330, 900, 600, -tilt)
            s.owl_at(pose, s.g(i, 420), 2810, 400)
    spots = [("spark", 1830, 230), ("target", 180, 230), ("bell", 1830, 230), ("magnifier", 180, 230), ("trophy", 1830, 230),
             ("pie", 180, 230), ("candles", 1830, 260), ("target", 180, 230), ("spark", 1830, 230), ("pie", 1830, 230)]
    for i, (kind, x, y) in enumerate(spots):
        {"spark": lambda: spark(s, i, x, y, 40), "target": lambda: target(s, i, x, y, 44),
         "bell": lambda: bell(s, i, x, y, 44, rot=-10), "magnifier": lambda: magnifier(s, i, x, y, 44),
         "trophy": lambda: trophy(s, i, x, y, 56), "pie": lambda: pie(s, i, x, y, 54),
         "candles": lambda: candles(s, i, x, y, 0.9)}[kind]()
    for seam, name in enumerate(["footprints", "sparkles", "rising", "feather", "loop", "footprints", "feather", "rising", "sparkles"]):
        link(s, name, seam, 2760, 2760 if name != "rising" else 2830, 170)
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
