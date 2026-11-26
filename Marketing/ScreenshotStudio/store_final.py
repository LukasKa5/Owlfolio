"""Three final App Store concepts in the original "Phones and Cards" style, nine images each.

Every element is fitted, not placed by hand: each image measures where its headline ends, keeps room above the
element for Dippy, and scales the phone or card (turned, if it's turned) so it sits fully inside the image with a
margin. Pills are kept inside the image too. Cards come from final_cards.py, cut exactly at their edges.
Images 8 and 9 are the current set's, on the same sky.

Run:  python3 Marketing/ScreenshotStudio/store_final.py Marketing/ScreenshotStudio/Raw Marketing
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import compose as C
import concepts as K
import editorial as E
import final_cards as F
import search_trio as T
import store_a as A

W, H = 1320, 2868
MINT, WHITE, INK = (47, 230, 160), (255, 255, 255), (10, 27, 46)
MARGIN = 60
BOTTOM = H - 70
DIPPY = 280
PILL = 68
MOMENTS = [(0.38, "sun", 130, 1935), (0.08, "sun", 395, 960), (0.0, "sun", 660, 870), (0.06, "sun", 925, 960),
           (0.3, "sun", 1190, 1700), (0.55, "moon", 140, 1440, "sun", 1235, 1960), (0.82, "moon", 460, 960),
           (1.0, "moon", 860, 900), (1.0, "moon", 1190, 1240)]


class Image_:
    """One screenshot being composed: its index on the wide canvas and where its free space starts."""

    def __init__(self, canvas, raw, i):
        self.c, self.raw, self.i = canvas, raw, i
        self.top = 200

    def headline(self, text, size=200):
        lines = text.count("\n") + 1
        T.headline(self.c, self.i, text, size, 200)
        self.top = 200 + round(lines * size * 1.04) + 20

    def number(self, text, size=240):
        d = ImageDraw.Draw(self.c)
        f = C.font(C.ROUNDED, size, "Heavy")
        while d.textlength(text, font=f) > W - 2 * MARGIN:
            size -= 8
            f = C.font(C.ROUNDED, size, "Heavy")
        d.text((W * self.i + W / 2, self.top + 10), text, font=f, fill=MINT, anchor="mt")
        self.top += round(size * 1.05) + 20

    def fit(self, layer, angle, top, bottom, max_width=W - 2 * MARGIN):
        """Scales a layer so, turned by `angle`, it fits between `top` and `bottom` and inside the margins."""
        a = math.radians(abs(angle))
        w, h = layer.size
        bw = w * math.cos(a) + h * math.sin(a)
        bh = w * math.sin(a) + h * math.cos(a)
        k = min(max_width / bw, (bottom - top) / bh, 1.0)
        if k < 1:
            layer = layer.resize((round(w * k), round(h * k)), Image.LANCZOS)
        return layer

    def place(self, layer, cx, cy, angle, shadow=170):
        T.put(self.c, K.rotated(layer, angle) if angle else layer, W * self.i + cx, cy, shadow=shadow)
        return (W * self.i + cx, cy), layer.size, angle

    def perch(self, spot, pose, along):
        center, size, angle = spot
        E.perch_on(self.c, self.raw, pose, center, size, angle, along=along, height=DIPPY)

    def pill(self, text, cx, cy, size=68, angle=0):
        f = C.font(C.ROUNDED, size, "Heavy")
        width = ImageDraw.Draw(self.c).textlength(text, font=f) + size * 1.5
        cx = min(max(cx, MARGIN + width / 2), W - MARGIN - width / 2)
        cy = min(cy, BOTTOM - size)
        A.pill(self.c, text, W * self.i + cx, cy, size, angle=angle)


def phone_image(img, kit, screen, pills=(), pose="look-right", angle=-3, height=1940, overlay=None, bottom=BOTTOM):
    """A big phone, Dippy on its top corner, its points in pills over its lower part."""
    top = img.top + DIPPY + 20
    phone = img.fit(kit.phone(screen, height), angle, top, bottom)
    a = math.radians(abs(angle))
    bh = phone.width * math.sin(a) + phone.height * math.cos(a)
    cy = top + bh / 2
    spot = img.place(phone, W / 2, cy, angle)
    img.perch(spot, pose, 0.78 if angle < 0 else 0.22)
    if overlay is not None:
        card = img.fit(overlay, -angle, 0, 520, max_width=W - 2 * MARGIN - 80)
        img.place(card, W / 2, cy - bh * 0.12, -angle)
    sides = [(W / 2 + 210, cy + bh * 0.28, 3), (W / 2 - 190, cy + bh * 0.4, -4)]
    for text, (x, y, a2) in zip(pills, sides):
        img.pill(text, x, y, PILL, a2)


def card_image(img, card, pill=None, pose="look-down", angle=-3):
    """A big card, Dippy on its corner, its point in a pill under it."""
    top = img.top + DIPPY + 20
    room = BOTTOM - (170 if pill else 0)
    card = img.fit(card, angle, top, room)
    a = math.radians(abs(angle))
    bh = card.width * math.sin(a) + card.height * math.cos(a)
    cy = top + bh / 2 + max(0, (room - top - bh) * 0.35)
    spot = img.place(card, W / 2, cy, angle)
    img.perch(spot, pose, 0.82 if angle < 0 else 0.18)
    if pill:
        img.pill(pill, W / 2, cy + bh / 2 + 110, PILL, -angle / 1.5)


def scatter_image(img, cards, pill=None, pose="look-down"):
    """Two or three cards laid down like stickers, overlapping a little, Dippy on the top one."""
    top = img.top + DIPPY + 20
    room = BOTTOM - (150 if pill else 0)
    n = len(cards)
    angles = [-5, 4, -3][:n]
    offsets = [-70, 80, -40][:n]
    share = (room - top) / (n - 0.18 * (n - 1))
    fitted = [img.fit(card, a, 0, share, max_width=W - 2 * MARGIN - 140) for card, a in zip(cards, angles)]
    heights = [c.width * math.sin(math.radians(abs(a))) + c.height * math.cos(math.radians(abs(a))) for c, a in zip(fitted, angles)]
    total = sum(heights) - 0.18 * sum(heights[1:])
    y = top + max(0, (room - top - total) / 2)
    spots = []
    for card, a, dx, bh in zip(fitted, angles, offsets, heights):
        spots.append(img.place(card, W / 2 + dx, y + bh / 2, a))
        y += bh * 0.82
    img.perch(spots[0], pose, 0.8)
    if pill:
        img.pill(pill, W / 2 + 120, room + 70, 64, 3)


def number_image(img, kit, number, element, kind="phone", pose="look-down", angle=3, pill=None):
    """One big number in mint, then the phone or card it comes from."""
    img.number(number)
    if kind == "phone":
        phone_image(img, kit, element, (pill,) if pill else (), pose=pose, angle=angle)
    else:
        card_image(img, element, pill, pose=pose, angle=angle)


class Kit:
    def __init__(self, raw):
        self.get, self.rawf = K.screens(raw)
        self.raw = Path(raw)

    def screen(self, name):
        if name.startswith("new/"):
            return Image.open(self.raw / f"{name}.png").convert("RGB")
        return self.rawf(name).convert("RGB") if name == "scene-lock" else self.get(name)

    def phone(self, name, height):
        return K.phone(self.screen(name), height)


card = lambda key: F.card(key, 1200)


def classic(img, kit):
    """A · The original mix, all the way: phones and cards take turns, one pill each, Dippy on everything."""
    steps = [
        lambda m: (m.headline("Track your\n*portfolio.*"), phone_image(m, kit, "iphone-home", ["+17.7% this year"], "look-down-left", -3)),
        lambda m: (m.headline("Tell me where\nyou'd *buy.*"), card_image(m, card("plan"), "Buy at $206 – $218", "look-down", 3)),
        lambda m: (m.headline("I'll *alert* you."), phone_image(m, kit, "scene-lock", ["28 kinds of alerts"], "look-down", -3)),
        lambda m: (m.headline("See the odds\n*before you buy.*"), card_image(m, card("odds"), "65% within 30 days", "look-down", 3)),
        lambda m: (m.headline("Are you beating\nthe *market?*"), card_image(m, card("matchup"), "+41.4 points", "look-down-left", -3)),
        lambda m: (m.headline("Is the crowd\n*scared or greedy?*", 186), phone_image(m, kit, "iphone-flock", ["284 investors"], "look-left", 3)),
        lambda m: (m.headline("Build passive\n*income.*"), number_image(m, kit, "$40 a month", "new/income", "phone", "look-right", -3)),
    ]
    return steps


def smart(img, kit):
    """B · Plan to Profit: the newest features, playful: stickers of real cards between phones."""
    steps = [
        lambda m: (m.headline("Buy the dip.\n*With a plan.*"), phone_image(m, kit, "new/stock", ["Buy at $206", "65% in 30 days"], "look-right", -4)),
        lambda m: (m.headline("28 smart\n*alerts.*"), scatter_image(m, [card("smart-dips"), card("smart-trend"), card("smart-momentum")], None, "surprise")),
        lambda m: (m.headline("I'll *alert* you."), phone_image(m, kit, "scene-lock", ["Live on your Lock Screen"], "look-down", 3, overlay=card("live"))),
        lambda m: (m.headline("Did the crowd\n*buy the dip?*"), scatter_image(m, [card("crowd-dips"), card("crowd-vote")], "50% did", "look-down")),
        lambda m: (m.headline("Every stock,\n*one calm list.*"), phone_image(m, kit, "new/watchlist", ["6 up today"], "look-left", 3)),
        lambda m: (m.headline("Money that\n*pays you.*"), scatter_image(m, [card("income-hero"), card("income-chart"), card("income-tip")], None, "blush")),
        lambda m: (m.headline("Know your\n*investor style.*"), scatter_image(m, [card("profile-owl"), card("streak")], "Patient dip hunter", "wink")),
    ]
    return steps


def numbers(img, kit):
    """C · Numbers: one big number tells each image's story, the phone or card under it proves it."""
    steps = [
        lambda m: (m.headline("Your portfolio,\n*at a glance.*", 190), number_image(m, kit, "$122,064", "iphone-home", "phone", "look-right", -3)),
        lambda m: (m.headline("Your *buy zone.*", 190), number_image(m, kit, "$206 – $218", card("plan"), "card", "look-down", 3)),
        lambda m: (m.headline("Alerts for\n*every move.*", 190), number_image(m, kit, "28 kinds", "scene-lock", "phone", "look-down", -3)),
        lambda m: (m.headline("Chance it dips\n*to your zone.*", 190), number_image(m, kit, "65%", card("odds"), "card", "surprise", 3)),
        lambda m: (m.headline("Points ahead of\n*the S&P 500.*", 190), number_image(m, kit, "+41.4", card("matchup"), "card", "blush", -3)),
        lambda m: (m.headline("Investors,\n*all anonymous.*", 190), number_image(m, kit, "284", card("investors"), "card", "look-down", 3)),
        lambda m: (m.headline("Passive income,\n*planned.*", 190), number_image(m, kit, "$40/mo", "new/income", "phone", "look-left", -3)),
    ]
    return steps


CONCEPTS = [("A-classic-mix", "Classic Mix", classic), ("B-plan-to-profit", "Plan to Profit", smart),
            ("C-numbers-mix", "Numbers Mix", numbers)]


def main(raw, marketing):
    kit = Kit(raw)
    today = marketing / "AppStore" / "iPhone-6.9"
    tail = [Image.open(today / "08.png").convert("RGB"), Image.open(today / "09.png").convert("RGB")]
    out = marketing / "Concepts" / "StoreFinal"
    out.mkdir(parents=True, exist_ok=True)
    rows = []
    for key, title, make in CONCEPTS:
        c = C.ForestStory((W, H), 9, 1500, moments=MOMENTS).canvas
        for i, step in enumerate(make(None, kit)):
            step(Image_(c, raw, i))
        shots = [c.crop((W * i, 0, W * (i + 1), H)).convert("RGB") for i in range(7)] + tail
        folder = out / key
        folder.mkdir(exist_ok=True)
        for n, shot in enumerate(shots, 1):
            shot.save(folder / f"{n:02d}.png")
        rows.append((title, shots))
        print("rendered", key, flush=True)
    h, label, gap = 700, 60, 16
    w = round(W * h / H)
    sheet = Image.new("RGB", (label + 9 * (w + gap), len(rows) * (h + 90) + 20), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for r, (title, shots) in enumerate(rows):
        y = 20 + r * (h + 90)
        d.text((label, y), f"{'ABC'[r]} · {title}", font=C.font(C.ROUNDED, 44, "Heavy"), fill=(0, 0, 0))
        for n, shot in enumerate(shots):
            tile = shot.resize((w, h), Image.LANCZOS)
            mask = Image.new("L", (w, h), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, h), radius=24, fill=255)
            sheet.paste(tile, (label + n * (w + gap), y + 70), mask)
    sheet.save(out / "overview.png")


# --- The final set: Classic Mix combined with the current images ---------------------------------------------

def forest_eyes(canvas, i, avoid, region=(H - 1150, H - 140), count=3, seed=3, keep=False):
    """A few pairs of the flock's eyes in the trees of image `i`: only where the forest is solid and dark all around
    them on the image itself, clear of every box in `avoid`, and well apart."""
    import random
    rng = random.Random(seed)
    spots = forest_eyes.spots if keep else []
    placed = 0
    for _ in range(20000):
        lx, y = rng.uniform(60, W - 60), rng.uniform(*region)
        size = rng.choice([18, 20, 22, 24])
        if any(x0 < lx < x1 and y0 < y < y1 for x0, y0, x1, y1 in avoid):
            continue
        ok = True
        # The whole neighbourhood must be the same dark tree, on a fine grid, so a gap between two firs fails.
        for dx in [k * size * 0.5 for k in range(-9, 10)]:
            for dy in [k * size * 0.5 for k in range(-6, 7)]:
                px = canvas.getpixel((round(W * i + lx + dx), min(H - 1, round(y + dy))))
                if sum(px[:3]) > 110:
                    ok = False
                    break
            if not ok:
                break
        if not ok:
            continue
        # Inside one tree's body: a little way out on both sides the row opens onto the sky (not a fir behind),
        # so eyes never sit in the dark band where the trunks merge.
        light = lambda x: sum(canvas.getpixel((round(W * i + x), round(y)))[:3]) > 300 if 0 <= x < W else False
        if not all(any(light(lx + side * d) for d in range(round(size * 4.5), round(size * 16), 4)) for side in (-1, 1)):
            continue
        if any(abs(lx - sx) < 260 and abs(y - sy) < 200 for sx, sy in spots):
            continue
        spots.append((lx, y))
        C.glowing_eyes(canvas, W * i + lx, y, size, look=rng.uniform(-0.6, 0.6))
        placed += 1
        if placed == count:
            break
    forest_eyes.spots = spots


def final_set(raw, marketing, canvas=None, out=None):
    """The App Store set (images 1 to 6 drawn here, 7 to 9 from playful.py). With `canvas`, draws images 1 to 6 on
    that background instead, into `out`, and leaves the App Store folders alone (background concepts)."""
    import playful as P
    kit = Kit(raw)
    raw = Path(raw)
    C.UNIFORM_TITLE = (160, 200)
    concept = canvas is not None
    c = canvas if concept else C.ForestStory((W, H), 9, 1500, moments=MOMENTS).canvas
    forest_eyes(c, 5, [(150, 0, 1180, 2380)])

    def headline(m, text, size=160):
        # The same headline type, size and height as every other image of the set.
        end = C.title(m.c, W * m.i, W, text, 200, size)
        m.top = end + 20
        return end

    m = Image_(c, raw, 0); headline(m, "Track your\n*portfolio.*")
    phone_image(m, kit, "iphone-home", ["+17.7% this year"], "look-down-left", -3)
    m = Image_(c, raw, 1); headline(m, "Tell me where\nyou'd *buy.*")
    card_image(m, card("plan"), "Buy at $206 – $218", "look-down", 3)
    # 3 · I'll alert you: the current image, the lock screen with its alert lifted out and Dippy sitting on it.
    C.title(c, W * 2, W, "I'll *alert* you.", 200, 160)
    lock = Image.open(raw / "scene-lock.png").convert("RGB")
    alert_card = C.lock_alert_card(raw, "en", width=1236)
    layer, pad = P.lifted_layer(lock, (42, 701, 1278, 938), 72, 1640, 1.16, card=alert_card)
    x0, y0, x1, _ = P.lifted_layer.card_rect
    sitter = C.owl_image(raw, "look-down-left", 220)
    layer.alpha_composite(sitter, (round(x1 - 70 - sitter.width / 2), round(y0 + 10 - sitter.height * 0.95)))
    turned = K.rotated(layer, -3)
    C.shadowed(c, turned, W * 2 + W / 2 + 120 - turned.width / 2, 1860 - turned.height / 2, blur=80, offset=50, opacity=170)
    # Its point as a pill over the phone's lower part, the way the other phones carry theirs.
    Image_(c, raw, 2).pill("28 kinds of alerts", W / 2 + 230, 2440, PILL, 3)
    m = Image_(c, raw, 3); headline(m, "See the odds\n*before you buy.*")
    card_image(m, card("odds"), "65% within 30 days", "look-down", 3)
    m = Image_(c, raw, 4); headline(m, "Are you beating\nthe *market?*")
    card_image(m, card("matchup"), "+41.4 points", "look-down-left", -3)
    m = Image_(c, raw, 5); headline(m, "Is the crowd\n*scared or greedy?*")
    # A little smaller, so the forest shows under it and the flock can watch from there too.
    phone_image(m, kit, "iphone-flock", [], "look-down", 3, bottom=H - 470)
    forest_eyes(c, 5, [], region=(H - 430, H - 90), count=2, seed=11, keep=True)

    today = marketing / "AppStore" / "iPhone-6.9"
    shots = [c.crop((W * i, 0, W * (i + 1), H)).convert("RGB") for i in range(6)]
    if concept:
        return shots
    shots += [Image.open(today / f"0{n}.png").convert("RGB") for n in (7, 8, 9)]
    out = marketing / "Concepts" / "StoreFinal" / "D-final"
    out.mkdir(parents=True, exist_ok=True)
    for n, shot in enumerate(shots, 1):
        shot.save(out / f"{n:02d}.png")
    C.contact_sheet([(f"{n:02d}", s) for n, s in enumerate(shots, 1)], out / "preview.png", height=900)
    # The real App Store set, in the three sizes App Store Connect takes.
    store = marketing / "AppStore"
    named = [(f"{n:02d}", shot) for n, shot in enumerate(shots, 1)]
    C.save(named, store / "iPhone-6.9")
    C.save(named, store / "iPhone-6.5", size=(1284, 2778))
    C.save(named, store / "iPhone-6.3", size=(1206, 2622))
    C.contact_sheet(named, store / "preview-iphone.png", height=900)
    return shots


if __name__ == "__main__":
    if len(sys.argv) > 3 and sys.argv[3] == "final":
        final_set(Path(sys.argv[1]), Path(sys.argv[2]))
    else:
        main(Path(sys.argv[1]), Path(sys.argv[2]))
