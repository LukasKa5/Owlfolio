"""Set A, fourth round: placed like a designer would, not stamped.

Every card, Dippy and headline is recorded as it's laid down, and the extras are then placed into what's left:
never on a card, a sticker, Dippy or a headline, kept far apart from each other, bigger, and chosen from a seeded
shuffle so no two images feel alike. Dippy's footprints walk across open space in any direction. The rings sit
outside the numbers they point at. The trophy and the coins are drawn properly, at 4x and scaled down.

Run (from Marketing/ScreenshotStudio):  python3 store_scrapbook_a4.py Raw ../AppStore/Scrapbook
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import store_floating as F
import store_scrapbook as S
import store_scrapbook_a2 as A
import store_scrapbook_a3 as B

NAVY, GREEN, MINT, AMBER = B.NAVY, B.GREEN, B.MINT, B.AMBER
RED = (230, 70, 80)
LIGHT_AMBER = (255, 214, 120)
N = A.N


# MARK: - A sheet that remembers what's taken

class Sheet(B.Sheet):
    def __init__(self, kit, size, unit, seed):
        super().__init__(kit, size, unit)
        self.taken = []
        self.marks = []
        self.rng = random.Random(seed)

    def headline(self, i, text, top, size):
        """The headline, and each of its lines blocked by its real width, so the corners beside a short line stay
        free for an extra."""
        self.head(i, text, top, size)
        f = C.font(C.ROUNDED, size, "Bold")
        probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
        lines = text.split("\n")
        widest = max(probe.textlength(l.replace("*", ""), font=f) for l in lines)
        k = min(1, self.W * 0.88 / widest)
        for n, line in enumerate(lines):
            w = probe.textlength(line.replace("*", ""), font=f) * k
            y = top + n * size * k * 1.06
            cx = self.g(i, self.W / 2)
            self.block(cx - w / 2 - 30 * self.u, y - 20 * self.u, cx + w / 2 + 30 * self.u, y + size * k * 1.15)

    def block(self, x0, y0, x1, y1):
        self.taken.append((x0, y0, x1, y1))

    def piece(self, key, i, x, y, w, h, rot=0, tape=True):
        card = super().piece(key, i, x, y, w, h, rot, tape)
        a = math.radians(abs(rot))
        bw = card.w * math.cos(a) + card.h * math.sin(a)
        bh = card.w * math.sin(a) + card.h * math.cos(a)
        pad = 40 * self.u  # the tape sticks out past the card
        self.block(self.g(i, x) - bw / 2 - pad, y - bh / 2 - pad, self.g(i, x) + bw / 2 + pad, y + bh / 2 + pad)
        return card

    def owl_at(self, pose, gx, bottom, h, flip=False):
        super().owl_at(pose, gx, bottom, h, flip)
        w = h * 0.9
        self.block(gx - w / 2, bottom - h, gx + w / 2, bottom)

    def free(self, x, y, r, gap):
        for x0, y0, x1, y1 in self.taken:
            if x0 - r - gap < x < x1 + r + gap and y0 - r - gap < y < y1 + r + gap:
                return False
        return True

    def spot(self, i, r, spread, top=0, bottom=None, edge=70):
        """The free place in image i for something of radius r, far from everything else, picked with a little
        chance among the best, so each image ends up different."""
        u = self.u
        bottom = bottom or self.H
        best = []
        for gx in range(round(edge + r), round(self.W - edge - r) + 1, 30):
            for y in range(round(max(top, edge) + r), round(bottom - edge - r) + 1, 30):
                x = self.g(i, gx)
                if not self.free(x, y, r, 26 * u):
                    continue
                near = min([math.dist((x, y), m) for m in self.marks] + [9e9])
                if near < spread:
                    continue
                # Prefer room: the distance to the nearest card or Dippy, and to other extras.
                room = min([max(x0 - x, x - x1, y0 - y, y - y1) for x0, y0, x1, y1 in self.taken] + [9e9])
                best.append((min(room, near / 2) + self.rng.uniform(0, 80 * u), x, y))
        if not best:
            return None
        best.sort(reverse=True)
        _, x, y = best[self.rng.randrange(min(4, len(best)))]
        self.marks.append((x, y))
        self.block(x - r, y - r, x + r, y + r)
        return x, y


# MARK: - The extras, drawn properly

def smooth_layer(size, draw):
    """Draws at 4x on its own canvas and scales down, so curves are clean."""
    k = 4
    big = Image.new("RGBA", (size[0] * k, size[1] * k), (0, 0, 0, 0))
    draw(ImageDraw.Draw(big), k)
    return big.resize(size, Image.LANCZOS)


def trophy(s, x, y, r):
    """A gold cup: rim, curved bowl with a shine and a star, two handles, stem and a two-step base."""
    w, h = round(r * 2.4), round(r * 2.6)

    def draw(d, k):
        cx = w * k / 2
        lw = round(r * 0.1 * k)
        top, bowl_h = r * 0.25 * k, r * 1.15 * k
        half = r * 0.82 * k
        # Handles behind the bowl.
        for side in (-1, 1):
            hx = cx + side * half
            d.arc((hx - r * 0.5 * k, top + r * 0.1 * k, hx + r * 0.5 * k, top + r * 0.95 * k),
                  270 if side > 0 else 90, 90 if side > 0 else 270, fill=NAVY + (255,), width=round(lw * 1.6))
            d.arc((hx - r * 0.5 * k + lw * 0.6, top + r * 0.1 * k + lw * 0.6, hx + r * 0.5 * k - lw * 0.6, top + r * 0.95 * k - lw * 0.6),
                  270 if side > 0 else 90, 90 if side > 0 else 270, fill=AMBER + (255,), width=round(lw * 0.5))
        # The bowl: a flat top curving into a round bottom.
        d.chord((cx - half, top - bowl_h * 0.6, cx + half, top + bowl_h), 0, 180, fill=AMBER + (255,), outline=NAVY + (255,), width=lw)
        d.rectangle((cx - half + lw / 2, top + lw / 2, cx + half - lw / 2, top + bowl_h * 0.22), fill=AMBER + (255,))
        d.line([(cx - half, top), (cx - half, top + bowl_h * 0.22)], fill=NAVY + (255,), width=lw)
        d.line([(cx + half, top), (cx + half, top + bowl_h * 0.22)], fill=NAVY + (255,), width=lw)
        # Rim.
        d.rounded_rectangle((cx - half * 1.08, top - r * 0.14 * k, cx + half * 1.08, top + r * 0.12 * k), radius=round(r * 0.1 * k),
                            fill=LIGHT_AMBER + (255,), outline=NAVY + (255,), width=lw)
        # Shine.
        d.arc((cx - half * 0.75, top - bowl_h * 0.1, cx + half * 0.2, top + bowl_h * 0.85), 120, 190, fill=(255, 245, 210, 255), width=round(lw * 1.1))
        # Star.
        sy = top + bowl_h * 0.42
        pts = []
        for n in range(10):
            a = -math.pi / 2 + n * math.pi / 5
            rr = r * (0.3 if n % 2 == 0 else 0.13) * k
            pts.append((cx + rr * math.cos(a), sy + rr * math.sin(a)))
        d.polygon(pts, fill=(255, 255, 255, 255))
        # Stem and base.
        stem_top = top + bowl_h
        d.rectangle((cx - r * 0.13 * k, stem_top - lw, cx + r * 0.13 * k, stem_top + r * 0.35 * k), fill=AMBER + (255,), outline=NAVY + (255,), width=lw)
        b1 = stem_top + r * 0.35 * k
        d.rounded_rectangle((cx - r * 0.5 * k, b1, cx + r * 0.5 * k, b1 + r * 0.24 * k), radius=round(r * 0.06 * k), fill=LIGHT_AMBER + (255,), outline=NAVY + (255,), width=lw)
        d.rounded_rectangle((cx - r * 0.72 * k, b1 + r * 0.2 * k, cx + r * 0.72 * k, b1 + r * 0.5 * k), radius=round(r * 0.08 * k), fill=NAVY + (255,))

    img = smooth_layer((w, h), draw)
    s.put(img, x, y, s.rng.choice([-8, -4, 5, 9]), shadow=0.3)


def coin(s, x, y, r):
    """Two gold coins, one leaning on the other: a rim, an inner ring, a $ and a glint."""
    w, h = round(r * 3.2), round(r * 2.4)

    def draw(d, k):
        lw = round(r * 0.09 * k)
        for cx, cy, rr in ((r * 1.15 * k, r * 1.3 * k, r * 0.95 * k), (r * 2.05 * k, r * 1.15 * k, r * 1.05 * k)):
            d.ellipse((cx - rr, cy - rr + lw, cx + rr, cy + rr + lw), fill=(214, 140, 20, 255))
            d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=AMBER + (255,), outline=NAVY + (255,), width=lw)
            d.ellipse((cx - rr * 0.74, cy - rr * 0.74, cx + rr * 0.74, cy + rr * 0.74), outline=(214, 140, 20, 255), width=round(lw * 0.8))
            f = C.font(C.ROUNDED, rr * 1.05, "Heavy")
            d.text((cx, cy + rr * 0.04), "$", font=f, fill=NAVY + (255,), anchor="mm")
            d.arc((cx - rr * 0.86, cy - rr * 0.86, cx + rr * 0.86, cy + rr * 0.86), 200, 250, fill=(255, 245, 210, 255), width=round(lw * 1.2))

    img = smooth_layer((w, h), draw)
    s.put(img, x, y, s.rng.choice([-10, -5, 6]), shadow=0.35)


def walk(s, x, y, r, angle=None):
    """Dippy's tracks across open space: five steps in a gentle curve, toes pointing the way he goes."""
    u = s.u
    angle = angle if angle is not None else s.rng.choice([-30, -10, 15, 35, 160, 200, 120, 60])
    a0 = math.radians(angle)
    bend = s.rng.choice([-0.25, 0.2, 0.3])
    steps = 5
    length = r * 1.7
    layer = Image.new("RGBA", s.c.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    col = GREEN + (235,)
    for k in range(steps):
        t = k / (steps - 1) - 0.5
        a = a0 + bend * t
        px = x + math.cos(a0) * length * t - math.sin(a0) * (length * 0.12 * (t * t * 4))
        py = y + math.sin(a0) * length * t + math.cos(a0) * (length * 0.12 * (t * t * 4))
        side = 1 if k % 2 else -1
        px += -math.sin(a) * side * 26 * u
        py += math.cos(a) * side * 26 * u
        rr = 17 * u
        d.ellipse((px - rr * 1.1, py - rr, px + rr * 1.1, py + rr), fill=col)
        for da in (-0.75, 0, 0.75):
            tx, ty = px + 34 * u * math.cos(a + da), py + 34 * u * math.sin(a + da)
            rt = 9 * u
            d.ellipse((tx - rt, ty - rt, tx + rt, ty + rt), fill=col)
    s.c.alpha_composite(layer)


def put_extra(s, kind, x, y, r):
    i = None
    if kind == "walk":
        walk(s, x, y, r)
    elif kind == "trophy":
        trophy(s, x, y, r * 0.8)
    elif kind == "coins":
        coin(s, x, y, r * 0.62)
    elif kind == "candles":
        B.candles(s, i, x, y, r / 95)
    elif kind == "bell":
        B.bell(s, i, x, y, r * 0.55, rot=s.rng.choice([-14, -6, 8, 14]))
    elif kind == "target":
        B.target(s, i, x, y, r * 0.62 / s.u)
    elif kind == "pie":
        B.pie(s, i, x, y, r * 0.8 / s.u)
    elif kind == "magnifier":
        B.magnifier(s, i, x, y, r * 0.48 / s.u)
    elif kind == "spark":
        B.spark(s, i, x, y, r * 0.55 / s.u)
        B.spark(s, i, x + r * 0.75, y + r * 0.5, r * 0.25 / s.u, GREEN)
    elif kind.startswith("tag:"):
        text, color = kind[4:].split("|")
        B.tag(s, i, x, y, text, color={"green": GREEN, "red": RED, "amber": AMBER}[color], rot=s.rng.choice([-7, -4, 5, 8]), size=round(58 * s.u))


# How big each extra is (its radius on a 1320-wide iPhone canvas).
SIZE = {"walk": 200, "trophy": 105, "coins": 95, "candles": 120, "bell": 95, "target": 85, "pie": 85, "magnifier": 90,
        "spark": 70}


def extras(s, i, kinds, top, spread=420):
    for kind in kinds:
        r = (SIZE.get(kind, 110) if not kind.startswith("tag:") else 120) * s.u
        place = s.spot(i, r, spread * s.u, top=top)
        if place:
            put_extra(s, kind, *place, r)


def ring(card, x0, y0, x1, y1):
    """A hand-drawn outline traced around a tile, in the gap around it, so it never crosses a digit: drawn with a
    marker, a slight wobble, and the stroke running a little past where it started, the way a pen does."""
    s = card.s
    u = s.u
    rx, ry = 0.035, 0.035 * card.w / card.h
    pts = []
    corners = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    for k in range(4):
        (ax, ay), (bx, by) = corners[k], corners[(k + 1) % 4]
        for t in [j / 16 for j in range(17)]:
            pts.append((ax + (bx - ax) * t, ay + (by - ay) * t))
    pts += pts[:10]
    out = []
    for n, (fx, fy) in enumerate(pts):
        wob = 0.004 * math.sin(n * 0.7)
        out.append(card.point(fx + wob, fy + wob * card.w / card.h))
    d = ImageDraw.Draw(s.c)
    d.line(out, fill=AMBER + (255,), width=round(9 * u), joint="curve")


def links(s, names, y_options, reach=210):
    """One thing across each cut, at a height where neither neighbour has a card, Dippy or another extra."""
    u = s.u
    for seam, name in enumerate(names):
        x = s.W * (seam + 1)
        ys = list(y_options)
        s.rng.shuffle(ys)
        for y in ys:
            if all(s.free(x + dx * reach * u, y + dy, 20 * u, 30 * u) for dx in (-1, -0.5, 0, 0.5, 1) for dy in (-110 * u, 0, 110 * u)):
                B.LINKS[name](s, x - reach * u, y, x + reach * u, y + (90 * u if name == "rising" else 0))
                s.block(x - reach * u, y - 180 * u, x + reach * u, y + 120 * u)
                break


# MARK: - iPhone

def iphone(kit):
    W, H = 1320, 2868
    s = Sheet(kit, (W, H), 1.0, seed=31)
    for i, t in enumerate(A.IPHONE_HEADS):
        s.headline(i, t, 200, 156)
    g = s.g
    c = s.piece("portfolio", 0, 640, 1480, 1060, 1400, -3)
    c.perch("wave", 300, 250)
    s.piece("widget-portfolio", 0, 700, 2470, 860, 400, 3)

    c = s.piece("stock", 1, 660, 1260, 1080, 1180, 3)
    s.piece("note-buy", 1, 660, 2060, 1160, 410, -3)

    c = s.piece("zone-editor", 2, 660, 1300, 1100, 960, -3)
    c.perch("look-down-left", 330, 230, flip=True)
    ring(c, 0.165, 0.5, 0.975, 0.685)
    s.piece("plan", 2, 680, 2320, 1000, 700, 3)

    c = s.piece("odds", 3, 660, 1580, 1100, 1600, 3)
    c.perch("look-down-left", 280, 250)
    ring(c, 0.022, 0.645, 0.505, 0.805)

    s.piece("etf-inside", 4, 640, 1330, 1040, 1200, -3)
    s.piece("overlap", 4, 620, 2290, 860, 580, 3)
    s.owl_at("look-left", g(4, 1170), 2840, 270)

    c = s.piece("matchup", 5, 660, 1500, 1100, 1440, -3)
    c.perch("blush", 320, 250)
    ring(c, 0.022, 0.232, 0.505, 0.405)

    s.piece("income", 6, 640, 900, 1100, 400, 3)
    s.piece("positions", 6, 660, 1680, 1100, 940, -3)
    s.owl_at("wink", g(6, 420), 2830, 360)

    c = s.piece("scanner", 7, 650, 1420, 1100, 1260, 3)
    c.perch("look-down-left", 320, 250)

    c = s.piece("crowd", 8, 650, 1380, 1120, 1260, -3)
    ring(c, 0.025, 0.16, 0.57, 0.385)
    s.owl_at("look-up", g(8, 1000), 2840, 340)

    c = s.piece("widget-plans", 9, 620, 1290, 980, 1000, -3)
    c.perch("wink", 250, 240)
    s.piece("widget-nvda", 9, 330, 2230, 450, 450, -6)
    s.piece("watch", 9, 920, 2260, 540, 780, 7, tape=False)

    links(s, ["footprints", "rising", "feather", "sparkles", "loop", "feather", "rising", "sparkles", "footprints"],
          [2800, 2740, 2680, 760, 700, 640])
    plan = [
        ["candles", "walk", "coins"],
        ["bell", "walk", "spark"],
        ["target", "walk"],
        ["spark", "candles", "walk"],
        ["pie", "magnifier"],
        ["trophy", "tag:+1.6 pts|green", "walk"],
        ["coins", "tag:$43/mo|amber", "spark"],
        ["magnifier", "tag:−50%|red", "walk"],
        ["bell", "walk", "spark"],
        ["target", "spark"],
    ]
    for i, kinds in enumerate(plan):
        extras(s, i, kinds, top=60)
    return s.images()


# MARK: - Mac

def mac(kit):
    W, H = 2880, 1800
    s = Sheet(kit, (W, H), 1.0, seed=7)
    for i, (head, main, acc, pose) in enumerate(A.MAC):
        s.headline(i, head, 90, 116)
        tilt = -2 if i % 2 == 0 else 2
        if main.startswith("mac-"):
            c = s.piece(main, i, 1440, 1070, 2200, 1220, tilt)
            if acc:
                s.piece(acc, i, 2280, 1500, 1000, 330, -tilt)
            c.perch(pose, (-1 if i % 2 == 0 else 1) * (c.w / 2 - 220), 230, flip=i % 2 == 1)
        else:
            a = s.piece(main, i, 820, 1030, 1020, 1300, tilt)
            if acc == "watch":
                s.piece("watch", i, 1900, 1030, 700, 1100, -tilt * 2, tape=False)
            elif acc:
                s.piece(acc, i, 1900, 1030, 880, 1200, -tilt * 2)
            s.owl_at(pose if pose != "look-down-left" else "look-left", s.g(i, 2620), 1740, 400)
            if main == "zone-editor":
                ring(a, 0.165, 0.5, 0.975, 0.685)
    links(s, ["footprints", "rising", "sparkles", "feather", "loop", "feather", "rising", "sparkles", "footprints"],
          [1700, 1640, 1580, 1500])
    plan = [["candles", "spark"], ["bell", "walk"], ["target", "spark"], ["walk", "pie"], ["trophy", "spark"],
            ["target", "walk"], ["pie", "magnifier"], ["magnifier", "tag:−50%|red"], ["coins", "walk"], ["spark", "bell"]]
    for i, kinds in enumerate(plan):
        extras(s, i, kinds, top=40, spread=500)
    return s.images()


# MARK: - iPhone Duo

def duo(kit):
    W, H = 2007, 2853
    s = Sheet(kit, (W, H), 1.3, seed=12)
    for key in ("duo-inner-home", "duo-inner-odds", "duo-inner-flock"):
        image = Image.open(kit.raw / f"{key}.png").convert("RGB")
        kit.cache[key] = F.rounded(image.crop((0, 0, image.width, round(image.height * 0.86))), 96)
    for i, (head, main, acc, pose) in enumerate(A.DUO):
        s.headline(i, head, 210, 168)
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
            c = s.piece(main, i, W / 2, 1700, 1500, 1420, tilt)
            c.perch(pose, (1 if left else -1) * (c.w / 2 - 230), 280, flip=left)
        else:
            s.piece(main, i, W / 2 - 300, 1380, 1050, 1350, tilt)
            if acc:
                s.piece(acc, i, W / 2 + 420, 2330, 900, 600, -tilt)
            s.owl_at(pose, s.g(i, 420), 2810, 400)
    links(s, ["footprints", "sparkles", "rising", "feather", "loop", "footprints", "feather", "rising", "sparkles"],
          [2780, 2700, 2620, 820, 760])
    plan = [["spark", "walk"], ["target"], ["bell", "walk"], ["magnifier", "spark"], ["trophy"],
            ["pie", "walk"], ["candles"], ["target", "walk"], ["spark", "bell"], ["pie"]]
    for i, kinds in enumerate(plan):
        extras(s, i, kinds, top=40, spread=520)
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
