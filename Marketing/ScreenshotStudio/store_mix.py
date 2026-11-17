"""Ten "Phones and Cards" concepts for the iPhone App Store set, nine images each. Every concept has its own style,
headlines and feature order, and uses cards and screens the current set doesn't: the watchlist, the stock page, the
smart alerts, the alerts list, the crowd report, passive income, the investor profile, the daily brief, achievements
and Dippy's wardrobe, Today's Market and the Live Activity. Cards are cut at their exact edges (cards_detect.py).
Image 8 ("One owl, every device") and image 9 ("Sleep well") are the current set's, on the same sky.

Run:  python3 Marketing/ScreenshotStudio/store_mix.py Marketing/ScreenshotStudio/Raw Marketing
"""

import math
import sys
import textwrap
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import concepts as K
import editorial as E
import playful as P
import search_trio as T
import store_a as A

W, H = 1320, 2868
MINT, WHITE, INK = (47, 230, 160), (255, 255, 255), (10, 27, 46)
COUNT = 9
MOMENTS = [(0.38, "sun", 130, 1580), (0.08, "sun", 395, 960), (0.0, "sun", 660, 870), (0.06, "sun", 925, 960),
           (0.3, "sun", 1190, 1400), (0.55, "moon", 140, 1440, "sun", 1235, 1720), (0.82, "moon", 460, 960),
           (1.0, "moon", 860, 900), (1.0, "moon", 1190, 1240)]

# Real cards, cut at their measured edges: (capture, box).
CARD = {
    "stock-hero": ("stock", (36, 354, 1284, 1836)),
    "stock-plan": ("stock", (60, 2033, 1260, 2591)),
    "alert-amzn": ("alerts", (60, 717, 1260, 1706)),
    "alert-filters": ("alerts", (40, 520, 1260, 668)),
    "smart-dips": ("smart", (60, 407, 1260, 955)),
    "smart-trend": ("smart", (60, 1199, 1260, 1750)),
    "smart-momentum": ("smart", (60, 1994, 1260, 2534)),
    "crowd-dips": ("crowd", (60, 585, 1260, 1164)),
    "crowd-conviction": ("crowd", (60, 1230, 1260, 1982)),
    "crowd-vote": ("crowd", (60, 2048, 1260, 2386)),
    "income-hero": ("income", (40, 342, 1278, 818)),
    "income-chart": ("income", (60, 1006, 1260, 1652)),
    "income-tip": ("income", (60, 1774, 1260, 2180)),
    "profile-owl": ("profile", (40, 358, 1278, 1260)),
    "profile-dna": ("profile", (60, 1456, 1260, 2592)),
    "brief-hello": ("brief", (60, 486, 1260, 697)),
    "brief-movers": ("brief", (60, 965, 1260, 1984)),
    "streak": ("progress", (60, 471, 1260, 1062)),
    "portfolio-tiles": ("portfolio", (60, 375, 1260, 1123)),
    "positions": ("portfolio", (60, 1618, 1260, 2560)),
    "watch-summary": ("watchlist", (60, 696, 1260, 889)),
    "watch-list": ("watchlist", (60, 1006, 1260, 2303)),
    "market": ("board", (60, 745, 1260, 1846)),
    "live": ("live", (105, 600, 1215, 1002)),
    "wardrobe": ("wardrobe", (24, 150, 1296, 1440)),
}
# Rows inside lists, for "exploded" lists.
ROWS = {
    "watch": ("watchlist", [(60, 1006 + i * 260, 1260, 1263 + i * 260) for i in range(5)]),
    "market": ("board", [(60, round(883 + i * 192.6), 1260, round(883 + (i + 1) * 192.6)) for i in range(5)]),
    "dna": ("profile", [(60, round(1456 + i * 227), 1260, round(1456 + (i + 1) * 227)) for i in range(5)]),
    "movers": ("brief", [(60, round(965 + i * 204), 1260, round(965 + (i + 1) * 204)) for i in range(5)]),
}
SCREEN = {"stock", "alerts", "income", "profile", "brief", "watchlist", "crowd", "portfolio", "smart", "flocktab",
          "progress", "board", "ask"}


class Kit:
    def __init__(self, raw):
        self.raw = Path(raw)
        self.cache = {}

    def capture(self, name):
        if name not in self.cache:
            path = self.raw / "new" / f"{name}.png"
            if not path.exists():
                path = self.raw / f"{name}.png"
            self.cache[name] = Image.open(path).convert("RGB")
        return self.cache[name]

    def card(self, key, width, max_height=None):
        name, box = CARD[key]
        x0, y0, x1, y1 = box
        if max_height and (y1 - y0) * width / (x1 - x0) > max_height:
            width = round(max_height * (x1 - x0) / (y1 - y0))
        return K.piece(self.capture(name), box, width, radius=round(64 * width / 1200))

    def row(self, key, index, width):
        name, boxes = ROWS[key]
        return K.piece(self.capture(name), boxes[index], width, radius=round(48 * width / 1200))

    def phone(self, name, height):
        return K.phone(self.capture(name), height)


# --- Drawing helpers --------------------------------------------------------------------------------------------

def put(c, i, layer, cx, cy, angle=0, shadow=170):
    turned = K.rotated(layer, angle) if angle else layer
    T.put(c, turned, W * i + cx, cy, shadow=shadow)
    return (W * i + cx, cy), layer.size, angle


def perch(c, kit, spot, pose, along=0.8, height=270):
    center, size, angle = spot
    E.perch_on(c, kit.raw, pose, center, size, angle, along=along, height=height)


def pill(c, i, text, cx, cy, size=70, angle=0):
    A.pill(c, text, W * i + cx, cy, size, angle=angle)


def say(c, i, text, x, y, tip, size=62):
    P.speech(c, text, W * i + x, y, (W * i + tip[0], tip[1]), max_width=700, size=size)


def number(c, i, text, y, size=250, color=MINT):
    d = ImageDraw.Draw(c)
    f = C.font(C.ROUNDED, size, "Heavy")
    while d.textlength(text, font=f) > W * 0.86:
        size -= 8
        f = C.font(C.ROUNDED, size, "Heavy")
    d.text((W * i + W / 2, y), text, font=f, fill=color, anchor="mt")
    return y + size


def lens(c, i, kit, capture, spot, center, diameter=560, zoom=1.6):
    """A magnifier over one detail of a screen, ringed in white."""
    shot = kit.capture(capture)
    r = diameter / zoom / 2
    crop = shot.crop((round(spot[0] - r), round(spot[1] - r), round(spot[0] + r), round(spot[1] + r))).resize((diameter, diameter), Image.LANCZOS)
    mask = Image.new("L", (diameter * 4, diameter * 4), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, diameter * 4, diameter * 4), fill=255)
    mask = mask.resize((diameter, diameter), Image.LANCZOS)
    tile = Image.new("RGBA", (diameter + 24, diameter + 24), (0, 0, 0, 0))
    ring = Image.new("L", (tile.width * 4, tile.height * 4), 0)
    ImageDraw.Draw(ring).ellipse((0, 0, tile.width * 4, tile.height * 4), fill=255)
    tile.paste((255, 255, 255, 255), (0, 0), ring.resize(tile.size, Image.LANCZOS))
    crop = crop.convert("RGBA")
    crop.putalpha(mask)
    tile.alpha_composite(crop, (12, 12))
    put(c, i, tile, center[0], center[1], shadow=190)


def exploded(c, kit, i, key, top, width=1120, gap=34, count=4, stagger=60):
    """A list taken apart: each row its own floating card, staggered."""
    y = top
    spots = []
    for n in range(count):
        row = kit.row(key, n, width)
        dx = stagger if n % 2 else -stagger
        spots.append(put(c, i, row, W / 2 + dx, y + row.height / 2, 1.2 if n % 2 else -1.2))
        y += row.height + gap
    return spots, y


def headline(c, i, text, size=200, top=200):
    return T.headline(c, i, text, size, top)


# --- The ten concepts -------------------------------------------------------------------------------------------
# Each image is a function (c, kit, i). The phones are the app's own screens; the cards are cut out of them.

def concept_plan(c, kit):
    """1 · Plan and Pounce: the buy-the-dip loop, step by step. Tilted cards and phones take turns, green pills."""
    def i0(c, kit, i=0):
        headline(c, i, "Buy the dip.\n*With a plan.*")
        ph = kit.phone("stock", 1880)
        s = put(c, i, ph, W / 2, 1900, -3)
        perch(c, kit, s, "look-right", along=0.78, height=290)
        pill(c, i, "Your stock, your price", W / 2 + 120, 2480, 66, angle=-2)
    def i1(c, kit, i=1):
        headline(c, i, "Name your\n*price.*")
        card = kit.card("stock-plan", 1160)
        s = put(c, i, card, W / 2, 1100 + card.height / 2, -3)
        perch(c, kit, s, "look-down", along=0.82)
        pill(c, i, "Buy at $206 – $218", W / 2, 1980, 72, angle=2)
    def i2(c, kit, i=2):
        headline(c, i, "28 smart\n*alerts.*")
        a = kit.card("smart-dips", 1100); b = kit.card("smart-momentum", 1100)
        put(c, i, b, W / 2 + 50, 1800, 4)
        s = put(c, i, a, W / 2 - 30, 1240, -3)
        perch(c, kit, s, "surprise", along=0.84, height=260)
    def i3(c, kit, i=3):
        headline(c, i, "Dippy *pings*\nyou.")
        ph = kit.phone("scene-lock", 1880)
        put(c, i, ph, W / 2 - 60, 1950, -4)
        live = kit.card("live", 1080)
        s = put(c, i, live, W / 2 + 40, 1190, 3)
        perch(c, kit, s, "look-down", along=0.85, height=250)
    def i4(c, kit, i=4):
        headline(c, i, "Did the crowd\n*buy the dip?*", 186)
        card = kit.card("crowd-dips", 1160)
        s = put(c, i, card, W / 2, 1050 + card.height / 2, 3)
        perch(c, kit, s, "look-down", along=0.2)
        pill(c, i, "50% bought · +5.3% a month later", W / 2, 1880, 56, angle=-2)
    def i5(c, kit, i=5):
        headline(c, i, "Your watchlist,\n*at a glance.*", 190)
        ph = kit.phone("watchlist", 1880)
        s = put(c, i, ph, W / 2, 1900, 3)
        perch(c, kit, s, "look-left", along=0.22, height=280)
    def i6(c, kit, i=6):
        headline(c, i, "Build passive\n*income.*")
        hero = kit.card("income-hero", 1160)
        chart = kit.card("income-chart", 1080)
        put(c, i, chart, W / 2 + 40, 1720, 3)
        s = put(c, i, hero, W / 2 - 20, 1060, -3)
        perch(c, kit, s, "blush", along=0.8, height=250)
    return [i0, i1, i2, i3, i4, i5, i6]


def concept_exploded(c, kit):
    """2 · Exploded: lists taken apart into floating rows, phones in between. Light, airy, very readable."""
    def i0(c, kit, i=0):
        headline(c, i, "All your stocks.\n*One calm list.*", 188)
        spots, _ = exploded(c, kit, i, "watch", 900)
        perch(c, kit, spots[0], "look-down", along=0.82)
    def i1(c, kit, i=1):
        headline(c, i, "Set it once.\n*Dippy watches.*", 188)
        ph = kit.phone("alerts", 1900)
        s = put(c, i, ph, W / 2, 1900, -3)
        perch(c, kit, s, "look-right", along=0.78, height=280)
    def i2(c, kit, i=2):
        headline(c, i, "What moved\n*today?*")
        spots, _ = exploded(c, kit, i, "market", 920, count=5, stagger=50)
        perch(c, kit, spots[0], "surprise", along=0.82, height=250)
    def i3(c, kit, i=3):
        headline(c, i, "Every stock,\n*every detail.*", 190)
        ph = kit.phone("stock", 1900)
        s = put(c, i, ph, W / 2, 1900, 3)
        perch(c, kit, s, "look-left", along=0.22, height=280)
    def i4(c, kit, i=4):
        headline(c, i, "Your investor\n*DNA.*")
        spots, _ = exploded(c, kit, i, "dna", 900, count=5, stagger=40)
        perch(c, kit, spots[0], "blush", along=0.82, height=250)
    def i5(c, kit, i=5):
        headline(c, i, "The flock's\n*mood.*")
        ph = kit.phone("flocktab", 1900)
        put(c, i, ph, W / 2, 1900, -3)
    def i6(c, kit, i=6):
        headline(c, i, "Your morning\n*brief.*")
        hello = kit.card("brief-hello", 1100)
        put(c, i, hello, W / 2, 960, -2)
        spots, _ = exploded(c, kit, i, "movers", 1160, count=5, stagger=40)
    return [i0, i1, i2, i3, i4, i5, i6]


def concept_numbers(c, kit):
    """3 · Numbers First: one big number tells each image's story; the card or phone proves it."""
    def i0(c, kit, i=0):
        headline(c, i, "Your portfolio,\n*today.*", 190)
        number(c, i, "+$554", 640)
        card = kit.card("portfolio-tiles", 1120)
        s = put(c, i, card, W / 2, 1120 + card.height / 2, -2)
        perch(c, kit, s, "blush", along=0.82, height=250)
    def i1(c, kit, i=1):
        headline(c, i, "Alerts you'll\n*actually use.*", 190)
        number(c, i, "28", 640, 300)
        a = kit.card("smart-trend", 1100)
        s = put(c, i, a, W / 2, 1300 + a.height / 2, 2)
        perch(c, kit, s, "surprise", along=0.18, height=250)
    def i2(c, kit, i=2):
        headline(c, i, "The odds,\n*before you buy.*", 190)
        number(c, i, "65%", 640)
        ph = kit.phone("stock", 1640)
        put(c, i, ph, W / 2, 1960, -3)
    def i3(c, kit, i=3):
        headline(c, i, "Dips the crowd\n*bought.*", 190)
        number(c, i, "50%", 640)
        card = kit.card("crowd-dips", 1120)
        s = put(c, i, card, W / 2, 1130 + card.height / 2, 3)
        perch(c, kit, s, "look-down", along=0.2, height=250)
    def i4(c, kit, i=4):
        headline(c, i, "Passive income,\n*planned.*", 190)
        number(c, i, "$40/mo", 640)
        ph = kit.phone("income", 1640)
        s = put(c, i, ph, W / 2, 1960, 3)
        perch(c, kit, s, "look-left", along=0.22, height=260)
    def i5(c, kit, i=5):
        headline(c, i, "Investors\n*like you.*")
        number(c, i, "284", 640, 300)
        card = kit.card("crowd-conviction", 1120)
        put(c, i, card, W / 2, 1320 + card.height / 2, -2)
    def i6(c, kit, i=6):
        headline(c, i, "A streak worth\n*keeping.*", 190)
        number(c, i, "1 min", 640)
        card = kit.card("streak", 1120)
        s = put(c, i, card, W / 2, 1130 + card.height / 2, -3)
        perch(c, kit, s, "look-down", along=0.82, height=250)
        pill(c, i, "a day with Dippy", W / 2, 1130 + card.height + 140, 64, angle=2)
    return [i0, i1, i2, i3, i4, i5, i6]


def concept_talks(c, kit):
    """4 · Dippy Talks: every image is something Dippy tells you, in his green bubble, beside the screen."""
    def i0(c, kit, i=0):
        headline(c, i, "Meet your\n*stock owl.*")
        hello = kit.card("brief-hello", 1180)
        put(c, i, hello, W / 2, 1130, -2)
        ph = kit.phone("brief", 1500)
        put(c, i, ph, W / 2, 2060, 3)
        C.perch(c, kit.raw, "wave", W * i + 300, 1010, 300)
    def i1(c, kit, i=1):
        headline(c, i, "Tell him\n*your price.*")
        card = kit.card("stock-plan", 1150)
        put(c, i, card, W / 2, 1230 + card.height / 2, 2)
        C.perch(c, kit.raw, "look-down", W * i + W / 2 + 330, 1228, 290)
        say(c, i, "I'll watch it!", 120, 890, (W / 2 + 230, 1010))
    def i2(c, kit, i=2):
        headline(c, i, "He watches\n*28 signals.*")
        ph = kit.phone("smart", 1800)
        put(c, i, ph, W / 2 - 40, 1960, -3)
        C.perch(c, kit.raw, "surprise", W * i + W / 2 + 330, 1080, 270)
        say(c, i, "Golden cross!", 90, 830, (W / 2 + 240, 960))
    def i3(c, kit, i=3):
        headline(c, i, "He knows the\n*crowd.*")
        card = kit.card("crowd-conviction", 1150)
        put(c, i, card, W / 2, 1230 + card.height / 2, -2)
        C.perch(c, kit.raw, "look-down", W * i + W / 2 - 330, 1228, 290)
        say(c, i, "Balanced today.", 640, 890, (W / 2 - 230, 1010))
    def i4(c, kit, i=4):
        headline(c, i, "He reads\n*your style.*")
        card = kit.card("profile-owl", 1150)
        put(c, i, card, W / 2, 1230 + card.height / 2, 2)
        C.perch(c, kit.raw, "blush", W * i + W / 2 + 330, 1228, 290)
        say(c, i, "Patient dip hunter!", 60, 890, (W / 2 + 230, 1010))
    def i5(c, kit, i=5):
        headline(c, i, "He plans\n*your income.*")
        ph = kit.phone("income", 1800)
        put(c, i, ph, W / 2 + 40, 1960, 3)
        C.perch(c, kit.raw, "look-right", W * i + W / 2 - 330, 1080, 270)
        say(c, i, "$500 a month by 2043.", 560, 830, (W / 2 - 240, 960))
    def i6(c, kit, i=6):
        headline(c, i, "And he dresses\n*for the job.*", 190)
        card = kit.card("wardrobe", 1180, max_height=1500)
        put(c, i, card, W / 2, 1150 + card.height / 2, -2)
        C.perch(c, kit.raw, "wink", W * i + W / 2 + 340, 1150, 280)
        say(c, i, "Pick my hat!", 140, 830, (W / 2 + 250, 950))
    return [i0, i1, i2, i3, i4, i5, i6]


def concept_lens(c, kit):
    """5 · Look Closer: a phone in each image with a magnifier on the one detail that matters."""
    spots = [("stock", (400, 560), "The live price.\n*Every 15 min.*"), ("alerts", (520, 1330), "Your zone,\n*always on.*"),
             ("smart", (720, 620), "Smart alerts,\n*plain words.*"), ("crowd", (330, 1520), "Crowd wisdom,\n*anonymous.*"),
             ("income", (900, 1380), "Income that\n*grows.*"), ("profile", (520, 700), "Know your\n*style.*"),
             ("watchlist", (1000, 1100), "Movers,\n*at a glance.*")]
    funcs = []
    for n, (screen, spot, head) in enumerate(spots):
        def f(c, kit, i=n, screen=screen, spot=spot, head=head):
            headline(c, i, head, 196)
            angle = -3 if i % 2 == 0 else 3
            ph = kit.phone(screen, 1860)
            put(c, i, ph, W / 2, 1930, angle)
            # Where the detail sits on the phone (screen pixels to canvas, close enough for a tilted phone).
            k = 1860 / 2868 * 0.93
            cx = W / 2 + (spot[0] - 660) * k
            cy = 1930 + (spot[1] - 1434) * k
            lens(c, i, kit, screen, spot, (cx + (120 if i % 2 == 0 else -120), cy), 600, 1.7)
            C.perch(c, kit.raw, ["look-down", "look-down", "surprise", "look-down", "blush", "look-up", "look-left"][i],
                    W * i + cx + (120 if i % 2 == 0 else -120), cy - 300, 230)
        funcs.append(f)
    return funcs


def concept_fan(c, kit):
    """6 · Fanned Decks: two or three real cards fanned like a hand of cards; one phone image for breathing room."""
    def fan(c, kit, i, keys, top, pose):
        cards = [kit.card(k, 1060, max_height=760) for k in keys]
        angles = [-6, 3, -1][:len(cards)]
        y = top
        spots = []
        for n, (card, a) in enumerate(zip(cards, angles)):
            spots.append(put(c, i, card, W / 2 + (n - 1) * 40, y + card.height / 2, a))
            y += card.height * 0.72
        perch(c, kit, spots[-1], pose, along=0.82, height=250)
    def i0(c, kit, i=0):
        headline(c, i, "Everything about\n*your money.*", 188)
        fan(c, kit, i, ["portfolio-tiles", "positions"], 960, "blush")
    def i1(c, kit, i=1):
        headline(c, i, "Alerts for\n*every move.*", 196)
        fan(c, kit, i, ["smart-dips", "smart-trend", "smart-momentum"], 900, "surprise")
    def i2(c, kit, i=2):
        headline(c, i, "One stock,\n*whole story.*")
        ph = kit.phone("stock", 1900)
        s = put(c, i, ph, W / 2, 1920, -3)
        perch(c, kit, s, "look-right", along=0.78, height=280)
    def i3(c, kit, i=3):
        headline(c, i, "What the\n*crowd* sees.")
        fan(c, kit, i, ["crowd-dips", "crowd-vote", "crowd-conviction"], 900, "look-down")
    def i4(c, kit, i=4):
        headline(c, i, "Plan your\n*dividends.*")
        fan(c, kit, i, ["income-hero", "income-chart", "income-tip"], 900, "blush")
    def i5(c, kit, i=5):
        headline(c, i, "Your investor\n*profile.*")
        fan(c, kit, i, ["profile-owl", "profile-dna"], 900, "look-down")
    def i6(c, kit, i=6):
        headline(c, i, "A minute\n*a day.*")
        fan(c, kit, i, ["brief-hello", "brief-movers", "streak"], 900, "wave")
    return [i0, i1, i2, i3, i4, i5, i6]


def concept_rising(c, kit):
    """7 · Rising: a big phone rising from the bottom of every image, the card that matters floating above it."""
    pairs = [("watchlist", "watch-summary", "Watch your\n*stocks.*", "look-down"),
             ("stock", "stock-plan", "Draw your\n*buy zone.*", "look-down"),
             ("alerts", "alert-filters", "Every alert,\n*sorted.*", "surprise"),
             ("smart", "live", "Live on your\n*Lock Screen.*", "look-down"),
             ("crowd", "crowd-vote", "Vote with\n*the flock.*", "blush"),
             ("income", "income-hero", "Income,\n*month by month.*", "look-down"),
             ("profile", "profile-owl", "Meet your\n*inner investor.*", "wink")]
    funcs = []
    for n, (screen, key, head, pose) in enumerate(pairs):
        def f(c, kit, i=n, screen=screen, key=key, head=head, pose=pose):
            headline(c, i, head, 196)
            ph = kit.phone(screen, 2350)
            put(c, i, ph, W / 2, 1820 + ph.height / 2, 0, shadow=150)
            card = kit.card(key, 1120, max_height=640)
            s = put(c, i, card, W / 2, 1500 - card.height / 2 + 40, -3 if i % 2 == 0 else 3)
            perch(c, kit, s, pose, along=0.82 if i % 2 == 0 else 0.18, height=250)
        funcs.append(f)
    return funcs


def concept_twins(c, kit):
    """8 · Twin Phones: two phones per image, each pair telling one thing from two sides."""
    pairs = [("watchlist", "stock", "Your stocks,\n*inside out.*"), ("stock", "smart", "Pick a price.\n*Pick signals.*"),
             ("alerts", "scene-lock", "Set it.\n*Get pinged.*"), ("crowd", "flocktab", "One crowd.\n*Zero names.*"),
             ("income", "portfolio", "Grow your\n*income.*"), ("profile", "progress", "Your style.\n*Your streak.*"),
             ("brief", "board", "Your day,\n*in a minute.*")]
    funcs = []
    for n, (back, front, head) in enumerate(pairs):
        def f(c, kit, i=n, back=back, front=front, head=head):
            headline(c, i, head, 196)
            side = -1 if i % 2 == 0 else 1
            put(c, i, kit.phone(back, 1720), W / 2 + side * 290, 1960, side * 7, shadow=130)
            s = put(c, i, kit.phone(front, 1800), W / 2 - side * 170, 1990, -side * 3)
            perch(c, kit, s, ["look-right", "look-down", "surprise", "look-down", "blush", "wink", "wave"][i],
                  along=0.75 if side > 0 else 0.25, height=270)
        funcs.append(f)
    return funcs


def concept_chips(c, kit):
    """9 · Playful: cards scattered at angles like stickers, pills everywhere, Dippy in the middle of it all."""
    def scatter(c, kit, i, keys, pose, pills):
        layout = [(-140, 1180, -6), (150, 1650, 5), (-90, 2160, -3)]
        spots = []
        for key, (dx, cy, a) in zip(keys, layout):
            card = kit.card(key, 940, max_height=600)
            spots.append(put(c, i, card, W / 2 + dx, cy, a))
        perch(c, kit, spots[0], pose, along=0.8, height=240)
        for (text, x, y, a) in pills:
            pill(c, i, text, x, y, 58, angle=a)
    def i0(c, kit, i=0):
        headline(c, i, "Stocks,\n*but fun.*", 220)
        scatter(c, kit, i, ["watch-summary", "portfolio-tiles", "streak"], "wave", [("+$554 today", 940, 2560, 4)])
    def i1(c, kit, i=1):
        headline(c, i, "Alerts with\n*personality.*")
        scatter(c, kit, i, ["smart-dips", "alert-filters", "smart-momentum"], "surprise", [("28 kinds", 980, 2580, -3)])
    def i2(c, kit, i=2):
        headline(c, i, "Your plan,\n*in one look.*")
        ph = kit.phone("stock", 1860)
        s = put(c, i, ph, W / 2, 1930, -4)
        perch(c, kit, s, "look-right", along=0.78, height=280)
        pill(c, i, "Buy at $206", 330, 2350, 64, angle=-6)
        pill(c, i, "65% in 30 days", 960, 2560, 60, angle=5)
    def i3(c, kit, i=3):
        headline(c, i, "Ask the\n*flock.*")
        scatter(c, kit, i, ["crowd-vote", "crowd-dips", "crowd-conviction"], "look-down", [("Anonymous", 980, 2600, 3)])
    def i4(c, kit, i=4):
        headline(c, i, "Money that\n*pays you.*")
        scatter(c, kit, i, ["income-hero", "income-chart", "income-tip"], "blush", [])
    def i5(c, kit, i=5):
        headline(c, i, "Dress up\n*Dippy.*", 220)
        card = kit.card("wardrobe", 1180, max_height=1560)
        s = put(c, i, card, W / 2, 1080 + card.height / 2, 3)
        perch(c, kit, s, "wink", along=0.2, height=270)
        pill(c, i, "Earn outfits", W / 2, 2700, 62, angle=-2)
    def i6(c, kit, i=6):
        headline(c, i, "Learn your\n*style.*")
        scatter(c, kit, i, ["profile-owl", "brief-hello", "streak"], "look-down", [])
    return [i0, i1, i2, i3, i4, i5, i6]


def concept_calm(c, kit):
    """10 · Editorial Calm: no tilts, big type, one element per image, Dippy small and quiet. Apple-page restraint."""
    items = [("phone", "watchlist", "Calm, clear\n*investing.*"), ("card", "stock-plan", "Your price.\n*Your plan.*"),
             ("card", "smart-dips", "The alerts\n*you need.*"), ("phone", "crowd", "The crowd,\n*quietly.*"),
             ("card", "income-hero", "Income,\n*on track.*"), ("card", "profile-owl", "Invest like\n*yourself.*"),
             ("phone", "brief", "One minute\n*a day.*")]
    funcs = []
    for n, (kind, key, head) in enumerate(items):
        def f(c, kit, i=n, kind=kind, key=key, head=head):
            headline(c, i, head, 210)
            if kind == "phone":
                ph = kit.phone(key, 1900)
                put(c, i, ph, W / 2, 1930, 0, shadow=130)
                C.perch(c, kit.raw, "look-down", W * i + W / 2 + 330, 1930 - ph.height / 2 + 30, 240)
            else:
                card = kit.card(key, 1180, max_height=1500)
                top = round(1150 + max(0, (1450 - card.height) / 2))
                put(c, i, card, W / 2, top + card.height / 2, 0, shadow=130)
                C.perch(c, kit.raw, "look-down", W * i + W / 2 + 330, top + 6, 240)
        funcs.append(f)
    return funcs


CONCEPTS = [
    ("01-plan-and-pounce", "Plan and Pounce", "The buy-the-dip loop, step by step", concept_plan),
    ("02-exploded", "Exploded Lists", "Lists taken apart into floating rows", concept_exploded),
    ("03-numbers-first", "Numbers First", "One big number per image", concept_numbers),
    ("04-dippy-talks", "Dippy Talks", "Dippy says each point in his bubble", concept_talks),
    ("05-look-closer", "Look Closer", "A magnifier on the detail that matters", concept_lens),
    ("06-fanned-decks", "Fanned Decks", "Real cards fanned like a hand", concept_fan),
    ("07-rising", "Rising", "Phones rise, their card floats above", concept_rising),
    ("08-twin-phones", "Twin Phones", "Two screens tell each story", concept_twins),
    ("09-stickers", "Stickers", "Cards scattered like stickers, pills", concept_chips),
    ("10-editorial-calm", "Editorial Calm", "No tilts, one element, big type", concept_calm),
]


def main(raw, marketing):
    kit = Kit(raw)
    today = marketing / "AppStore" / "iPhone-6.9"
    tail = [Image.open(today / "08.png").convert("RGB"), Image.open(today / "09.png").convert("RGB")]
    out = marketing / "Concepts" / "StoreMix"
    out.mkdir(parents=True, exist_ok=True)
    rows = []
    for key, title, note, make in CONCEPTS:
        story = C.ForestStory((W, H), COUNT, 1500, moments=MOMENTS)
        c = story.canvas
        for i, draw in enumerate(make(c, kit)):
            draw(c, kit)
        shots = [c.crop((W * i, 0, W * (i + 1), H)).convert("RGB") for i in range(7)] + tail
        folder = out / key
        folder.mkdir(exist_ok=True)
        for n, shot in enumerate(shots, 1):
            shot.save(folder / f"{n:02d}.png")
        C.contact_sheet([(f"{n:02d}", s) for n, s in enumerate(shots, 1)], folder / "preview.png", height=900)
        rows.append((title, note, shots))
        print("rendered", key, flush=True)
    h, label, gap = 560, 280, 14
    w = round(W * h / H)
    sheet = Image.new("RGB", (label + 9 * (w + gap), len(rows) * (h + 36) + 36), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for r, (title, note, shots) in enumerate(rows):
        y = 36 + r * (h + 36)
        d.text((20, y + 10), f"{r + 1}", font=C.font(C.ROUNDED, 80, "Heavy"), fill=(0, 0, 0))
        d.text((20, y + 120), title, font=C.font(C.ROUNDED, 30, "Bold"), fill=(0, 0, 0))
        for k, line in enumerate(textwrap.wrap(note, 17)):
            d.text((20, y + 166 + k * 32), line, font=C.font(C.ROUNDED, 24, "Medium"), fill=(90, 90, 95))
        for n, shot in enumerate(shots):
            tile = shot.resize((w, h), Image.LANCZOS)
            mask = Image.new("L", (w, h), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, h), radius=20, fill=255)
            sheet.paste(tile, (label + n * (w + gap), y), mask)
    sheet.save(out / "overview.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
