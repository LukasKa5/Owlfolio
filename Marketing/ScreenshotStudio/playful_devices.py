#!/usr/bin/env python3
"""The Playful App Store sets for iPad, Mac and iPhone Duo, in the same world as the iPhone set: Dippy's forest under
the icon's night, centered white headlines with mint words, real screens kept whole, Dippy as a friend on the
devices' edges, the flock's eyes in the trees, mint speech bubbles, and the promises at the end. Each set shows what
that device does best.

Usage: python3 playful_devices.py Raw ../AppStore
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import compose as C
import compose_mac as M
import concepts as K
import editorial as E
import playful as P
import store_a as A


class Set:
    """One device's set on a single wide canvas, with the helpers every image uses."""

    def __init__(self, raw_dir, size, count, forest, phases=None, lights=None, sky_top=0.25, moments=None):
        self.raw_dir = raw_dir
        self.W, self.H = size
        self.u = min(self.W / 1320, self.H / 2868 * 1.0) if self.H > self.W else self.H / 1800
        self.count = count
        self.forest_height = forest
        self.story = C.ForestStory(size, count, forest, phases=phases, lights=lights, sky_top=sky_top, moments=moments)
        self.canvas = self.story.canvas
        self.land = C.forest((self.W * count, forest), -10 ** 9, moon=False, drop=0.1, sky=False)

    def gx(self, i, local):
        return self.W * i + local

    def headline(self, i, text, top, size):
        return self.story.title(i, text, round(top), round(size))

    def subline(self, i, text, y, size):
        ImageDraw.Draw(self.canvas).text((self.gx(i, self.W / 2), y), text, font=C.font(C.ROUNDED, round(size), "Semibold"),
                                         fill=P.WHITE, anchor="ma", align="center", spacing=round(size * 0.22))

    def put(self, layer, cx, cy, shadow=170):
        C.shadowed(self.canvas, layer, cx - layer.width / 2, cy - layer.height / 2, blur=round(80 * self.u),
                   offset=round(50 * self.u), opacity=shadow)

    def owl(self, pose, height):
        return K.owl(self.raw_dir, pose, round(height))

    def perch(self, pose, center, size, angle, along, height):
        E.perch_on(self.canvas, self.raw_dir, pose, center, size, angle, along=along, height=round(height))

    def bubble(self, text, x, y, tip):
        P.speech(self.canvas, text, round(x), round(y), (round(tip[0]), round(tip[1])), max_width=round(440 * self.u),
                 size=round(60 * self.u))

    def eyes(self, i, avoid, count=7, snug=1.0):
        """The flock's eyes, only inside the trees (`snug` below 1 for narrower firs, like the Mac's): every point around them must be the front firs' darkest color on
        the image itself (so a lighter fir behind, showing in a gap, fails), and a little way out on both sides the
        row must open onto the sky, so they sit in one tree's body, never in the dark band where the trunks merge."""
        rng = random.Random(3 + i)
        spots = []
        top = self.H - self.forest_height
        dark = lambda x, y: sum(self.canvas.getpixel((round(x), min(self.H - 1, max(0, round(y)))))[:3]) < 110
        for _ in range(20000):
            lx = rng.uniform(60, self.W - 60)
            y = rng.uniform(top + self.forest_height * 0.18, top + self.forest_height * 0.72)
            size = rng.choice([16, 18, 20, 22, 24]) * self.u
            if avoid[0] < lx < avoid[2] and avoid[1] < y < avoid[3]:
                continue
            gx = self.W * i + lx
            if not all(dark(gx + dx, y + dy) for dx in [k * size * 0.5 * snug for k in range(-8, 9)]
                       for dy in [k * size * 0.5 * snug for k in range(-5, 6)]):
                continue
            reach = size * 16
            sky = lambda x: sum(self.canvas.getpixel((round(x), round(y)))[:3]) > 300
            edges = [next((d for d in range(round(size * 4.5 * snug), round(reach), 4) if sky(gx + side * d)), None)
                     for side in (-1, 1)]
            if None in edges:
                continue
            if any(abs(lx - sx) < 200 * self.u and abs(y - sy) < 160 * self.u for sx, sy, _ in spots):
                continue
            spots.append((lx, y, size))
            if len(spots) == count:
                break
        for lx, y, size in spots:
            C.glowing_eyes(self.canvas, self.gx(i, lx), y, size, look=rng.uniform(-0.6, 0.6))

    def promises_and_sleep(self, i, headline_size, pills_top, owl_height, moon):
        self.headline(i, "Sleep well.\n*I'm on watch.*", 200 * self.u, headline_size)
        C.promises_stacked(self.canvas, self.gx(i, self.W / 2), pills_top, ["No login", "No ads", "Any broker"], unit=self.u)
        # The moon is the sky's own, where it really stands tonight (see the set's sky story).
        sleeper = self.owl("sleep", owl_height)
        top = self.H - round(sleeper.height * 0.74)
        C.paste_clipped(self.canvas, sleeper, round(self.gx(i, self.W / 2) - sleeper.width / 2), top)
        C.sleepy_zs(self.canvas, self.gx(i, self.W / 2 + sleeper.width * 0.42), top - 140 * self.u, unit=1.4 * self.u)

    def frames(self):
        return self.story.frames([f"{i + 1:02d}" for i in range(self.count)])


def ipad(raw_dir):
    raw = C.Raw(raw_dir)
    s = Set(raw_dir, (2064, 2752), 6, 1400, sky_top=0.4, moments=[
            (0.38, "sun", 0.015), (0.06, "sun", 0.37), (0.0, "sun", 0.63), (0.24, "sun", 0.94), (0.6, "moon", 0.12), (1.0, "moon", 0.5)])
    W, H, u = s.W, s.H, s.u
    tablet = lambda name, height: C.Bezel("ipad-pro-13").device(C.fix_ipad_status(raw(name)), round(height))[0]

    # 1 · What the app does, the same promise as on iPhone; Dippy waving from the top of his iPad.
    end = s.headline(0, "Track your\n*portfolio.*", 170, 190)
    device = tablet("ipad-home", 1620)
    center = (s.gx(0, W / 2), 1860)
    s.put(K.rotated(device, -3), *center)
    s.perch("wave", center, device.size, -3, 0.8, 250)

    # 2 · Tell me where you'd buy: the stock page with its plan; Dippy looking down at it.
    s.headline(1, "Tell me where\nyou'd *buy.*", 190, 200)
    device = tablet("ipad-stock", 1700)
    center = (s.gx(1, W / 2), 1800)
    s.put(K.rotated(device, 3), *center)
    s.perch("look-down", center, device.size, 3, 0.2, 250)

    # 3 · It dipped: the alert over the Alerts page.
    end = s.headline(2, "I'll *alert* you.", 190, 200)
    s.subline(2, "28 kinds of alerts", end + 20, 100)
    device = tablet("ipad-alerts", 1520)
    s.put(K.rotated(device, -3), s.gx(2, W / 2), 1960)
    card = C.lock_alert_card(raw_dir, "en", width=1500)
    C.shadowed(s.canvas, card, s.gx(2, W / 2) - card.width / 2, end + 230, blur=40, offset=28, opacity=180)

    # 4 · The odds, Dippy thrilled on the corner.
    s.headline(3, "See the odds\n*before you buy.*", 190, 200)
    device = tablet("ipad-odds", 1660)
    center = (s.gx(3, W / 2 + 40), 1840)
    s.put(K.rotated(device, -3), *center)
    s.perch("surprise", center, device.size, -3, 0.2, 250)
    s.bubble("66% chance?\nI like it!", s.gx(3, 900), 700, (s.gx(3, 760), 880))

    # 5 · Every device.
    s.headline(4, "One owl,\n*every device.*", 190, 200)
    mac_screen = raw("mac-home").convert("RGB").crop((290, 0, 2360, 1344))
    laptop = P.macbook(mac_screen, 1640)
    s.put(laptop, s.gx(4, W / 2), 1340)
    C.perch(s.canvas, raw_dir, "wink", s.gx(4, W / 2 + 600), 1340 - laptop.height / 2 + 8, 240)
    phone = K.phone(K.screens(raw_dir)[0]("iphone-home"), 1100)
    s.put(K.rotated(phone, -4), s.gx(4, W / 2 + 520), 2130)
    small_tablet = tablet("ipad-home", 1150)
    s.put(K.rotated(small_tablet, 3), s.gx(4, W / 2 - 330), 2120)
    watch, _ = C.Bezel("watch-series-11").device(P.watch_home(raw), 560)
    s.put(K.rotated(watch, -5), s.gx(4, W / 2 + 120), 2420)

    # 6 · Sleep well.
    s.promises_and_sleep(5, 200, 720, 1400, (W - 260, 1180))
    return s.frames()


def mac_window(raw_dir, name, width, lift=None, scale=1.14, radius=46):
    """A real window capture of the Mac app (its own sidebar, toolbar and traffic lights), scaled to `width`, with
    one card lifted straight out of its place, larger and casting a shadow. Returns the layer, its padding, and the
    lifted card's top-right corner in the layer."""
    window = Image.open(Path(raw_dir) / f"macreal-{name}.png").convert("RGBA")
    k = width / window.width
    window = window.resize((round(width), round(window.height * k)), Image.LANCZOS)
    pad = 260
    layer = Image.new("RGBA", (window.width + pad * 2, window.height + pad * 2), (0, 0, 0, 0))
    layer.alpha_composite(window, (pad, pad))
    corner = None
    if lift:
        # Windows stay flat and whole; only the card's corner is kept, for what perches on it.
        x0, y0, x1, y1 = lift
        corner = (pad + x1 * k, pad + y0 * k)
    if False:
        crop = Image.open(Path(raw_dir) / f"macreal-{name}.png").convert("RGB").crop(lift)
        w = (x1 - x0) * k * scale
        card = crop.resize((round(w), round(crop.height * w / crop.width)), Image.LANCZOS).convert("RGBA")
        card.putalpha(C.rounded_mask(card.size, round(radius * k * scale)))
        cx, cy = pad + (x0 + x1) / 2 * k, pad + (y0 + y1) / 2 * k
        C.shadowed(layer, card, cx - card.width / 2, cy - card.height / 2, blur=46, offset=36, opacity=200)
        rim = Image.new("RGBA", card.size, (0, 0, 0, 0))
        ImageDraw.Draw(rim).rounded_rectangle((1, 1, card.width - 2, card.height - 2), radius=round(radius * k * scale),
                                              outline=(255, 255, 255, 90), width=3)
        layer.alpha_composite(rim, (round(cx - card.width / 2), round(cy - card.height / 2)))
        corner = (cx + card.width / 2, cy - card.height / 2)
    return layer, pad, window.size, corner


def mac(raw_dir):
    """The Mac set, built like the iPhone set so the two read as one: the same order, windows turned a little like the
    phones, Dippy sitting on each window's corner, the same mint pills, and the same sky story. The sun and then the
    moon step from left to right image by image, low on the left, up, across, and down, never jumping back."""
    raw = Path(raw_dir)
    # Placed in the Mac's own pixels; the sky story measures in a 1320-wide image's points.
    k = 1320 / 2880
    sky = [(0.38, "sun", 330, 1250), (0.08, "sun", 420, 640), (0.0, "sun", 2470, 600), (0.26, "sun", 2580, 1050),
           (0.58, "moon", 320, 1060, "sun", 2740, 1320), (0.85, "moon", 330, 420), (1.0, "moon", 2480, 700)]
    sky = [tuple(v * k if isinstance(v, (int, float)) and n > 0 else v for n, v in enumerate(m)) for m in sky]
    s = Set(raw_dir, (2880, 1800), 7, 760, sky_top=0.4, moments=sky)
    W, H = s.W, s.H
    TOP = 520
    PILL = 64

    def pill(i, text, cx, cy, angle):
        A.pill(s.canvas, text, s.gx(i, cx), cy, PILL, angle=angle)

    def page(i, text, name, angle, pose, along, width=1540, dx=0, pill_text=None):
        """A headline, the window turned by `angle` with Dippy on its top edge, and its point in a pill on its lower edge."""
        s.headline(i, text, 110, 128)
        layer, pad, size, _ = mac_window(raw, name, width)
        center = (s.gx(i, W / 2 + dx), TOP + size[1] / 2)
        s.put(K.rotated(layer, angle), *center)
        s.perch(pose, center, size, angle, along, 190)
        if pill_text:
            pill(i, pill_text, W / 2 + dx + (size[0] * 0.26 if angle < 0 else -size[0] * 0.26), TOP + size[1] - 10, -angle / 1.5)
        return center, size

    # 1 · Track your portfolio: the window, the menu bar's panel open over its side, Dippy waving on the window.
    s.headline(0, "Track your *portfolio.*", 110, 128)
    layer, pad, size, _ = mac_window(raw, "home", 1500)
    center = (s.gx(0, W / 2 - 80), TOP + size[1] / 2)
    s.put(K.rotated(layer, -2), *center)
    s.perch("wave", center, size, -2, 0.1, 200)
    pop = K.rotated(M.panel(raw, 700), 3)
    s.put(pop, s.gx(0, 2330), 860, shadow=190)
    M.menu_bar(s.canvas, s.gx(0, 0), raw)
    pill(0, "+17.7% this year", W / 2 - 420, TOP + size[1] - 20, 2)

    # 2 · Tell me where you'd buy: the Alerts window with every stock's zones.
    page(1, "Tell me where you'd *buy.*", "alerts", 2, "look-down", 0.9, pill_text="Buy at $206 – $218")

    # 3 · The odds, as on iPhone: Dippy on the window's corner, the chance in a pill.
    page(2, "See the odds *before you buy.*", "odds", -2, "look-down", 0.1, dx=60, pill_text="66% within 30 days")

    # 4 · Are you beating the market: the comparison, Dippy blushing, the result in a pill.
    page(3, "Are you beating the *market?*", "matchup", 2, "blush", 0.9, pill_text="+41.4 points")

    # 5 · The crowd at moonrise; the flock's eyes inside the trees.
    s.eyes(4, (640, 0, W - 640, H), count=4, snug=0.7)
    page(4, "Is the crowd *scared or greedy?*", "flock", -2, "look-down", 0.1)

    # 6 · Every device: the MacBook in the middle with Dippy on its lid, iPad, iPhone and watch beside it.
    s.headline(5, "One owl, *every device.*", 110, 128)
    mac_shot = Image.open(raw / "macreal-home.png").convert("RGB")
    laptop = P.macbook(mac_shot, 1420)
    lc = (s.gx(5, 1160), 520 + laptop.height / 2)
    s.put(laptop, *lc)
    C.perch(s.canvas, raw_dir, "wink", s.gx(5, 1160 + 480), 520 + 8, 180)
    graw = C.Raw(raw)
    tablet = C.Bezel("ipad-pro-13").device(C.fix_ipad_status(graw("ipad-home")), 1060)[0]
    s.put(K.rotated(tablet, 3), s.gx(5, 2180), 1120)
    phone = K.phone(K.screens(raw)[0]("iphone-home"), 860)
    s.put(K.rotated(phone, -4), s.gx(5, 2570), 1220)
    watch, _ = C.Bezel("watch-series-11").device(P.watch_home(graw), 460)
    s.put(K.rotated(watch, -5), s.gx(5, 1900), 1470)

    # 7 · Sleep well.
    i = 6
    s.headline(i, "Sleep well. *I'm on watch.*", 120, 140)
    C.promises(s.canvas, s.gx(i, W / 2), 340, ["No login", "No ads", "Any broker"], unit=1.5)
    sleeper = s.owl("sleep", 1050)
    top = H - round(sleeper.height * 0.68)
    C.paste_clipped(s.canvas, sleeper, round(s.gx(i, W / 2) - sleeper.width / 2), top)
    C.sleepy_zs(s.canvas, s.gx(i, W / 2 + 420), top - 100, unit=1.2)
    return s.frames()


def duo(raw_dir):
    raw = C.Raw(raw_dir)
    s = Set(raw_dir, (2007, 2853), 7, 1500, sky_top=0.4, moments=[
            (0.38, "sun", 0.015), (0.05, "sun", 0.37), (0.0, "sun", 0.63), (0.24, "sun", 0.94), (0.58, "moon", 0.15), (0.85, "moon", 0.5), (1.0, "moon", 0.85)])
    W, H = s.W, s.H
    inner = lambda name, height: C.Bezel("iphone-duo-inner-portrait").device(raw(name), round(height))[0]
    outer = lambda name, height: C.Bezel("iphone-duo-outer-portrait").device(raw(name), round(height))[0]

    # 1 · What the app does, the same promise as on iPhone, on the open Duo.
    end = s.headline(0, "Track your\n*portfolio.*", 170, 190)
    s.subline(0, "Made for iPhone Duo.", end + 36, 96)
    device = inner("duo-inner-home", 1640)
    center = (s.gx(0, W / 2), 1900)
    s.put(K.rotated(device, -3), *center)
    # Sitting calmly on the corner, as on iPhone, not mid-wave.
    s.perch("look-down-left", center, device.size, -3, 0.8, 250)
    A.pill(s.canvas, "+17.7% this year", s.gx(0, W / 2 + 300), center[1] + device.size[1] * 0.36, 96, angle=3)

    # 2 · Desk Mode: the Duo standing as a tent, seen straight on, so its whole Desk Mode screen faces you, flat and
    # whole; its shadow on the forest floor, Dippy sitting on the hinge along its top edge.
    s.headline(1, "Stand it up.\n*Desk Mode.*", 190, 210)
    front = C.Bezel("iphone-duo-outer-landscape", upside_down=True).device(raw("desk-mode"), 1100)[0]
    front = front.resize((1760, round(front.height * 1760 / front.width)), Image.LANCZOS)
    top = 1230
    left = round(s.gx(1, W / 2) - front.width / 2)
    floor = top + front.height
    shadow = Image.new("RGBA", (front.width + 400, 260), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse((120, 70, shadow.width - 120, 190), fill=(0, 0, 0, 170))
    from PIL import ImageFilter
    s.canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(36)), (left - 200, floor - 130))
    C.shadowed(s.canvas, front, left, top, blur=60, offset=30, opacity=150)
    C.perch(s.canvas, raw_dir, "blush", left + front.width * 0.5, top + 14, 300)
    s.subline(1, "A live ticker on your desk, all day.", floor + 150, 80)

    # 3 · Closed: the alert on the outside.
    end = s.headline(2, "I'll *alert* you.", 190, 210)
    s.subline(2, "28 kinds of alerts", end + 20, 100)
    device = outer("duo-outer-lock", 1600)
    s.put(K.rotated(device, -3), s.gx(2, W / 2), 1880)

    # 4 · The odds, Dippy thrilled.
    s.headline(3, "See the odds\n*before you buy.*", 190, 200)
    device = inner("duo-inner-odds", 1660)
    center = (s.gx(3, W / 2 + 40), 1880)
    s.put(K.rotated(device, -3), *center)
    s.perch("look-down", center, device.size, -3, 0.2, 250)
    A.pill(s.canvas, "66% within 30 days", s.gx(3, W / 2 + 40), center[1] + device.size[1] * 0.5 + 40, 96, angle=2)

    # 5 · The crowd, the flock's eyes in the trees.
    s.headline(4, "Is the crowd\n*scared or greedy?*", 190, 190)
    s.eyes(4, (330, 0, W - 330, 2620))
    device = inner("duo-inner-flock", 1880)
    s.put(K.rotated(device, 3), s.gx(4, W / 2), 1760)

    # 6 · Every device: the Mac at the back with Dippy on its lid, iPad, the open Duo and the watch in front.
    s.headline(5, "One owl,\n*every device.*", 190, 200)
    mac_screen = raw("mac-home").convert("RGB").crop((290, 0, 2360, 1344))
    laptop = P.macbook(mac_screen, 1560)
    s.put(laptop, s.gx(5, W / 2), 1420)
    C.perch(s.canvas, raw_dir, "wink", s.gx(5, W / 2 - 560), 1420 - laptop.height / 2 + 8, 220)
    tablet = C.Bezel("ipad-pro-13").device(C.fix_ipad_status(raw("ipad-home")), 1150)[0]
    s.put(K.rotated(tablet, 3), s.gx(5, W / 2 - 360), 2200)
    open_duo = inner("duo-inner-home", 1080)
    s.put(K.rotated(open_duo, -4), s.gx(5, W / 2 + 470), 2220)
    watch, _ = C.Bezel("watch-series-11").device(P.watch_home(raw), 540)
    s.put(K.rotated(watch, -5), s.gx(5, W / 2 + 70), 2500)

    # 7 · Sleep well.
    s.promises_and_sleep(6, 210, 740, 1450, (W - 260, 1240))
    return s.frames()


def main(raw_dir, out):
    for name, make, size in [("iPad-13", ipad, None), ("Mac-2880x1800", mac, None), ("iPhone-Duo-2007x2853", duo, None)]:
        shots = make(raw_dir)
        C.save(shots, out / name)
        if name.startswith("iPhone-Duo"):
            C.save(shots, out / "iPhone-Duo-1398x2034", size=(1398, 2034))
            C.contact_sheet(shots, out / "preview-duo.png", height=900)
        else:
            C.contact_sheet(shots, out / f"preview-{'ipad' if name.startswith('iPad') else 'mac'}.png", height=900 if name.startswith("iPad") else 600)
        print("rendered", name)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
