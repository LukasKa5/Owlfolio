"""Ten App Store concepts in StoreA's playful style: giant headlines, real pieces of the app lifted out large, a green
pill with the one number that matters, and Dippy sitting on what he's showing you. Only real screens are used.
Five concepts show no devices at all, two mix a few iPhones in, three show only iPhones. Each renders the first five
images (the ones search and the product page show first) on the current set's sky.

Run:  python3 Marketing/ScreenshotStudio/store_concepts.py Marketing/ScreenshotStudio/Raw Marketing/Concepts/StoreConcepts
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

import compose as C
import concepts as K
import editorial as E
import playful as P
import search_trio as T
import store_a as A

W, H = 1320, 2868
MINT, WHITE, INK = (47, 230, 160), (255, 255, 255), (10, 27, 46)

MOMENTS = [(0.38, "sun", 130, 1580), (0.08, "sun", 395, 960), (0.0, "sun", 660, 870), (0.06, "sun", 925, 960),
           (0.3, "sun", 1190, 1400)]

IMAGES = [
    dict(head="Track your\n*portfolio.*", screen="iphone-home", box=(55, 520, 1265, 2215), pill="+17.7% this year",
         say="Hi, I'm Dippy!", number="$122,064", second=("iphone-home-widgets", (118, 228, 1191, 722)),
         other="iphone-home-widgets", pose="look-right"),
    dict(head="Tell me where\nyou'd *buy.*", screen="iphone-plan", box=(60, 1756, 1260, 2800), pill="Buy at $206 – $218",
         say="Right here!", number="$206 – $218", second=("iphone-plan", (60, 1065, 1260, 1525)),
         other="iphone-odds", pose="look-down"),
    dict(head="I'll *alert* you.", screen="scene-lock", box=None, pill="28 kinds of alerts",
         say="It dipped!", number="28 alerts", second=("scene-lock", (44, 968, 1276, 1204)),
         other="iphone-home", pose="look-down"),
    dict(head="See the odds\n*before you buy.*", screen="iphone-odds", box=(60, 383, 1260, 2190), pill="66% within 30 days",
         say="66%? I like it!", number="66%", second=None, other="iphone-plan", pose="surprise"),
    dict(head="Are you beating\nthe *market?*", screen="iphone-matchup", box=(60, 400, 1260, 1890), pill="+41.4 points",
         say="We are!", number="+41.4", second=("iphone-matchup", (24, 1960, 1296, 2420)),
         other="iphone-flock", pose="blush"),
]


class Kit:
    def __init__(self, raw):
        self.raw = raw
        self.get, self.rawf = K.screens(raw)

    def screen(self, name):
        return self.rawf(name).convert("RGB") if name == "scene-lock" else self.get(name)

    def piece(self, d, width, max_height=None):
        if d["box"] is None:
            # The lock screen's three real notifications, stacked as they arrive.
            lock = self.screen("scene-lock")
            parts = [K.piece(lock, (44, y0, 1276, y1), width, radius=round(70 * width / 1232))
                     for y0, y1 in [(703, 938), (968, 1204), (1234, 1418)]]
            gap = round(26 * width / 1160)
            card = Image.new("RGBA", (width, sum(p.height for p in parts) + gap * 2), (0, 0, 0, 0))
            y = 0
            for part in parts:
                card.alpha_composite(part, (0, y))
                y += part.height + gap
        else:
            x0, y0, x1, y1 = d["box"]
            if max_height and (y1 - y0) * width / (x1 - x0) > max_height:
                width = round(max_height * (x1 - x0) / (y1 - y0))
            card = K.piece(self.screen(d["screen"]), d["box"], width, radius=round(64 * width / 1160))
        return card

    def second(self, d, width):
        name, box = d["second"]
        return K.piece(self.screen(name), box, width, radius=round(64 * width / 1160))

    def phone(self, name, height):
        return K.phone(self.screen(name), height)


def place(c, i, layer, cx, cy, angle=0, shadow=170):
    turned = K.rotated(layer, angle) if angle else layer
    T.put(c, turned, W * i + cx, cy, shadow=shadow)
    return (W * i + cx, cy), layer.size, angle


def perch(c, kit, spot, pose, along=0.8, height=280):
    center, size, angle = spot
    E.perch_on(c, kit.raw, pose, center, size, angle, along=along, height=height)


def bottom_of(spot):
    (cx, cy), size, _ = spot
    return cy + size[1] / 2


# --- Layouts, one per image ---------------------------------------------------------------------------------------

def cards(c, kit, i, d):
    """StoreA's image 2 everywhere: the card big and tilted, Dippy on its corner, the pill under it."""
    angle = -3 if i % 2 == 0 else 3
    card = kit.piece(d, 1150, max_height=1380)
    spot = place(c, i, card, W / 2, 1010 + card.height / 2, angle)
    perch(c, kit, spot, d["pose"], along=0.82 if angle < 0 else 0.18)
    A.pill(c, d["pill"], W * i + W / 2, min(H - 170, bottom_of(spot) + 150), 74, angle=-angle / 1.5)


def speech(c, kit, i, d):
    """The card, and Dippy saying the point in his green bubble."""
    angle = 2 if i % 2 == 0 else -2
    card = kit.piece(d, 1150, max_height=1500)
    top = 1080
    place(c, i, card, W / 2, top + card.height / 2, angle)
    right = i % 2 == 0
    feet_x = W * i + (W / 2 + 360 if right else W / 2 - 360)
    C.perch(c, kit.raw, d["pose"], feet_x, top - 8, 280)
    f = C.font(C.ROUNDED, 62, "Heavy")
    tw = ImageDraw.Draw(c).textlength(d["say"], font=f) + 96
    bx = feet_x - 170 - tw if right else feet_x + 170
    P.speech(c, d["say"], bx, top - 250, (feet_x - 110 if right else feet_x + 110, top - 150), max_width=700, size=62)


def numbers(c, kit, i, d):
    """One huge number in mint, then the card it comes from."""
    f = C.font(C.ROUNDED, 250, "Heavy")
    draw = ImageDraw.Draw(c)
    text = d["number"]
    size = 250
    while draw.textlength(text, font=f) > W * 0.86:
        size -= 10
        f = C.font(C.ROUNDED, size, "Heavy")
    draw.text((W * i + W / 2, 640), text, font=f, fill=MINT, anchor="mt")
    card = kit.piece(d, 1080, max_height=1380)
    spot = place(c, i, card, W / 2, 1290 + card.height / 2, -2 if i % 2 else 2)
    perch(c, kit, spot, d["pose"], along=0.82, height=230)


def deck(c, kit, i, d):
    """Two real cards fanned like a hand, Dippy on the top one."""
    if d["second"] is None:
        return cards(c, kit, i, d)
    back = kit.second(d, 1040)
    front = kit.piece(d, 1100, max_height=1150)
    total = front.height + back.height * 0.55
    top = 1010 + max(0, (1700 - total) / 2)
    place(c, i, back, W / 2 + 60, top + front.height + back.height / 2 - 120, 5)
    spot = place(c, i, front, W / 2 - 30, top + front.height / 2, -3)
    perch(c, kit, spot, d["pose"], along=0.8)


def calm(c, kit, i, d):
    """Flat, centered and quiet, the way Apple's own pages do it: the card, Dippy sitting on its top edge."""
    card = kit.piece(d, 1120, max_height=1560)
    top = 1010
    place(c, i, card, W / 2, top + card.height / 2, 0, shadow=130)
    C.perch(c, kit.raw, d["pose"], W * i + W / 2 + 330, top + 6, 280)


def out_of_phone(c, kit, i, d):
    """The phone behind, turned away; its card lifted out toward you, big."""
    phone = kit.phone(d["screen"], 1560)
    side = -1 if i % 2 == 0 else 1
    place(c, i, phone, W / 2 + side * 300, 1950, side * 8, shadow=140)
    card = kit.piece(d, 1000, max_height=1150)
    spot = place(c, i, card, W / 2 - side * 110, max(1760, 1000 + card.height / 2), -side * 3)
    perch(c, kit, spot, d["pose"], along=0.75 if side > 0 else 0.25, height=260)
    A.pill(c, d["pill"], W * i + W / 2 - side * 110, min(H - 190, bottom_of(spot) + 150), 66, angle=side * 2)


def rising(c, kit, i, d):
    """A big phone rising from the bottom edge, the card it holds lifted out above it."""
    phone = kit.phone(d["screen"], 2300)
    c_phone = Image.new("RGBA", phone.size, (0, 0, 0, 0))
    c_phone.alpha_composite(phone)
    place(c, i, c_phone, W / 2, 1880 + phone.height / 2, 0, shadow=150)
    card = kit.piece(d, 1060, max_height=760)
    spot = place(c, i, card, W / 2, 1010 + card.height / 2, -3 if i % 2 == 0 else 3)
    perch(c, kit, spot, d["pose"], along=0.8, height=250)


def mixed(c, kit, i, d):
    """Phones and cards taking turns: a phone where the whole screen matters, a card where one thing does."""
    return single_phone(c, kit, i, d) if i in (0, 2) else cards(c, kit, i, d)


def single_phone(c, kit, i, d):
    """One big iPhone, its point in a pill floating over it, Dippy on its top."""
    phone = kit.phone(d["screen"], 1860)
    angle = -3 if i % 2 == 0 else 3
    spot = place(c, i, phone, W / 2, 1930, angle)
    perch(c, kit, spot, d["pose"], along=0.78 if angle < 0 else 0.22, height=300)
    A.pill(c, d["pill"], W * i + W / 2 + (170 if i % 2 == 0 else -170), 2420, 70, angle=angle)


def two_phones(c, kit, i, d):
    """Two iPhones side by side, the main screen in front."""
    side = -1 if i % 2 == 0 else 1
    back = kit.phone(d["other"], 1720)
    place(c, i, back, W / 2 + side * 290, 1960, side * 7, shadow=130)
    front = kit.phone(d["screen"], 1800)
    spot = place(c, i, front, W / 2 - side * 170, 1980, -side * 3)
    perch(c, kit, spot, d["pose"], along=0.75 if side > 0 else 0.25, height=280)


CONCEPTS = [
    ("01-floating-cards", "Floating Cards", "No devices · StoreA image 2 on every image", cards, 210),
    ("02-dippys-words", "Dippy's Words", "No devices · Dippy says the point in a green bubble", speech, 210),
    ("03-big-numbers", "Big Numbers", "No devices · one huge number per image", numbers, 170),
    ("04-fanned-cards", "Fanned Cards", "No devices · two real cards per image", deck, 210),
    ("05-calm", "Calm and Flat", "No devices · Apple-like, centered, quiet", calm, 210),
    ("06-out-of-the-phone", "Out of the Phone", "A few iPhones · the card lifts out of its phone", out_of_phone, 200),
    ("07-rising-phone", "Rising Phone", "A few iPhones · the phone rises, its card above", rising, 200),
    ("08-mix", "Phones and Cards", "A few iPhones · phones and cards take turns", mixed, 210),
    ("09-one-iphone", "One Big iPhone", "Only iPhones · one large phone and a pill", single_phone, 200),
    ("10-two-iphones", "Two iPhones", "Only iPhones · two screens per image", two_phones, 200),
]


def render(kit, layout, head_size):
    c = C.ForestStory((W, H), len(IMAGES), 1500, moments=MOMENTS).canvas
    for i, d in enumerate(IMAGES):
        T.headline(c, i, d["head"], head_size, 200)
        layout(c, kit, i, d)
    return [c.crop((W * i, 0, W * (i + 1), H)).convert("RGB") for i in range(len(IMAGES))]


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    kit = Kit(raw)
    rows = []
    for key, title, note, layout, size in CONCEPTS:
        shots = render(kit, layout, size)
        folder = out / key
        folder.mkdir(exist_ok=True)
        for n, shot in enumerate(shots, 1):
            shot.save(folder / f"{n:02d}.png")
        rows.append((title, note, shots))
        print("rendered", key)
    # One overview: every concept's five images in a row, as they'd sit on the product page.
    h = 640
    w = round(W * h / H)
    gap, label = 18, 300
    sheet = Image.new("RGB", (label + 5 * (w + gap), len(rows) * (h + 40) + 40), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for r, (title, note, shots) in enumerate(rows):
        y = 40 + r * (h + 40)
        d.text((24, y + 20), f"{r + 1}", font=C.font(C.ROUNDED, 90, "Heavy"), fill=(0, 0, 0))
        d.text((24, y + 140), title, font=C.font(C.ROUNDED, 34, "Bold"), fill=(0, 0, 0))
        import textwrap
        for k, line in enumerate(textwrap.wrap(note, 18)):
            d.text((24, y + 190 + k * 36), line, font=C.font(C.ROUNDED, 26, "Medium"), fill=(90, 90, 95))
        for n, shot in enumerate(shots):
            tile = shot.resize((w, h), Image.LANCZOS)
            mask = Image.new("L", (w, h), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, h), radius=22, fill=255)
            sheet.paste(tile, (label + n * (w + gap), y), mask)
    sheet.save(out / "overview.png")
    sheet.resize((sheet.width // 2, sheet.height // 2), Image.LANCZOS).save(out / "overview-small.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
