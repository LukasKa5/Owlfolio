"""Ten concepts for the first three iPhone screenshots, the ones App Store search shows side by side at a third of
their size, where people decide in about a second.

Every concept lives in the store set's own world, so the search trio flows straight into images 4 to 9: the same
sun-driven sky (sunrise, morning, midday), Dippy's forest, white headlines with mint words, Dippy perched on what he
shows, the app's real screens and cards, and mint pills. What changes is the story the three tell. Type is bigger
than in the rest of the set, so it reads in the results.

Run:  python3 Marketing/ScreenshotStudio/search_concepts.py Marketing/ScreenshotStudio/Raw Marketing/Concepts/SearchTrio
Writes one folder per concept with 01-03.png, a search-results mock per concept, and overview.png with all ten next
to the current first three.
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import compose as C
import concepts as K
import editorial as E
import playful as P
import search_trio as T
import store_final as F

W, H = F.W, F.H
MINT, INK = F.MINT, F.INK
HEAD = 188          # headline size: bigger than the set's 160, so it reads at a third of the size in search
DIPPY = F.DIPPY
SKY = F.MOMENTS[:3]  # the first three moments of the set's day: sunrise, morning, midday


def stage():
    C.UNIFORM_TITLE = None
    return C.ForestStory((W, H), 3, 1500, moments=SKY).canvas


def headline(m, text, size=HEAD):
    end = C.title(m.c, W * m.i, W, text, 190, size)
    m.top = end + 24
    return end


def lock_phone(c, raw, i, cx=W / 2 + 60, cy=1880, height=1640, pose="look-down-left"):
    """The lock screen with its alert lifted out, Dippy on the alert, the way image 3 of the set shows it."""
    lock = Image.open(Path(raw) / "scene-lock.png").convert("RGB")
    alert = C.lock_alert_card(raw, "en", width=1236)
    layer, _ = P.lifted_layer(lock, (42, 701, 1278, 938), 72, height, 1.16, card=alert)
    x0, y0, x1, _ = P.lifted_layer.card_rect
    sitter = C.owl_image(raw, pose, 220)
    layer.alpha_composite(sitter, (round(x1 - 70 - sitter.width / 2), round(y0 + 10 - sitter.height * 0.95)))
    turned = K.rotated(layer, -3)
    C.shadowed(c, turned, W * i + cx - turned.width / 2, cy - turned.height / 2, blur=80, offset=50, opacity=170)


def big_dippy(c, raw, i, pose, height=1500, visible=0.62, dx=0):
    T.rise(c, raw, pose, W * i + W / 2 + dx, height, visible)


def watch(c, kit, i, cy=1900, height=1250, angle=-4):
    device, _ = C.Bezel("watch-series-11").device(P.watch_home(kit.rawf), height)
    T.put(c, K.rotated(device, angle), W * i + W / 2, cy)


# --- The ten concepts ------------------------------------------------------------------------------------------

def c01(c, raw, kit):
    """Buy the dip, with a plan: the app's promise in five words, then the plan, then the alert."""
    m = F.Image_(c, raw, 0); headline(m, "Buy the dip.\n*With a plan.*")
    F.phone_image(m, kit, "iphone-home", ["+17.7% this year"], "look-down-left", -3)
    m = F.Image_(c, raw, 1); headline(m, "Pick your\n*buy price.*")
    F.card_image(m, F.card("plan"), "Buy at $206 – $218", "look-down", 3)
    m = F.Image_(c, raw, 2); headline(m, "I'll *alert* you.")
    lock_phone(c, raw, 2)
    m.pill("The moment it dips", W / 2 + 200, 2440, F.PILL, 3)


def c02(c, raw, kit):
    """One sentence across three: you pick, Dippy watches, you buy."""
    m = F.Image_(c, raw, 0); headline(m, "You pick\n*a price.*")
    F.card_image(m, F.card("plan"), "Buy at $206 – $218", "look-down", -3)
    m = F.Image_(c, raw, 1); headline(m, "Dippy\n*watches.*")
    big_dippy(c, raw, 1, "look-up", 1700, 0.66)
    T.put(c, K.rotated(T.price_card(900), -4), W + W / 2, 1080)
    m = F.Image_(c, raw, 2); headline(m, "You buy\n*the dip.*")
    lock_phone(c, raw, 2)


def c03(c, raw, kit):
    """Three numbers that matter, each proven by the card under it."""
    for i, (title, number, key, pose, angle) in enumerate([
            ("Chance it dips\n*to your price.*", "65%", "odds", "surprise", 3),
            ("Kinds of\n*smart alerts.*", "28", "smart-dips", "look-down", -3),
            ("Points ahead of\n*the S&P 500.*", "+41.4", "matchup", "blush", 3)]):
        m = F.Image_(c, raw, i); headline(m, title, 170)
        F.number_image(m, kit, number, F.card(key), "card", pose, angle)


def c04(c, raw, kit):
    """Meet Dippy first: the face from the icon, big, then what he does for you."""
    m = F.Image_(c, raw, 0); headline(m, "Meet Dippy.\n*Your stock owl.*")
    big_dippy(c, raw, 0, "wave", 1900, 0.7)
    m = F.Image_(c, raw, 1); headline(m, "Tell him\n*your price.*")
    F.card_image(m, F.card("plan"), "Buy at $206 – $218", "look-down", 3)
    m = F.Image_(c, raw, 2); headline(m, "He tells you\n*when.*")
    lock_phone(c, raw, 2)


def c05(c, raw, kit):
    """The dip as one line: a price falls across the three images into the buy zone, Dippy waits in it, and it bounces."""
    from PIL import ImageFilter
    zone_top, zone_bottom = 1760, 2000
    layer = Image.new("RGBA", c.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rectangle((0, zone_top, 3 * W, zone_bottom), fill=MINT + (40,))
    for y in (zone_top, zone_bottom):
        for x in range(0, 3 * W, 70):
            d.line([(x, y), (x + 40, y)], fill=MINT + (190,), width=6)
    c.alpha_composite(layer)
    pts = [(-40, 1080), (300, 1170), (640, 1420), (920, 1690), (1180, 1640), (W + 220, 1850), (W + 520, 1930), (W + 800, 1880),
           (W + 1100, 1900), (2 * W + 200, 1660), (2 * W + 560, 1320), (2 * W + 940, 1100), (3 * W + 40, 940)]
    glow = Image.new("RGBA", c.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).line(pts, fill=MINT + (170,), width=70, joint="curve")
    c.alpha_composite(glow.filter(ImageFilter.GaussianBlur(30)))
    ImageDraw.Draw(c).line(pts, fill=MINT + (255,), width=18, joint="curve")
    m = F.Image_(c, raw, 0); headline(m, "Stocks\n*dip.*")
    T.put(c, K.rotated(T.price_card(1120), -4), W / 2, 2420)
    m = F.Image_(c, raw, 1); headline(m, "Your zone\n*waits.*")
    sit = C.owl_image(raw, "look-down", 460)
    C.paste_clipped(c, sit, round(W + 660 - sit.width / 2), round(1915 - sit.height * 0.96))
    m.pill("Buy at $206 – $218", W / 2, 2340, 78, -2)
    m = F.Image_(c, raw, 2); headline(m, "You buy\n*low.*")
    T.put(c, K.rotated(T.card(raw, 1236), 3), 2 * W + W / 2, 2420)


def c06(c, raw, kit):
    """Alerts where you already look: the Lock Screen, the Dynamic Island, your wrist."""
    m = F.Image_(c, raw, 0); headline(m, "Alerts the\n*moment it dips.*")
    lock_phone(c, raw, 0, cx=W / 2 + 40)
    m = F.Image_(c, raw, 1); headline(m, "Live on your\n*Lock Screen.*")
    F.card_image(m, F.card("live"), "In the Dynamic Island too", "look-down", -3)
    m = F.Image_(c, raw, 2); headline(m, "And on\n*your wrist.*")
    watch(c, kit, 2)
    E.perch_on(c, raw, "look-down-left", (2 * W + W / 2, 1900), (720, 1250), -4, along=0.8, height=DIPPY)


def c07(c, raw, kit):
    """Calm and private: the reasons people trust a money app, said plainly."""
    m = F.Image_(c, raw, 0); headline(m, "Stock alerts\n*that stay calm.*")
    F.phone_image(m, kit, "iphone-home", [], "look-down-left", -3)
    m = F.Image_(c, raw, 1); headline(m, "Private\n*by design.*")
    C.promises_stacked(c, W + W / 2, 900, ["No login", "No ads", "Any broker"], unit=1.25)
    big_dippy(c, raw, 1, "idle", 1500, 0.55)
    m = F.Image_(c, raw, 2); headline(m, "Free\n*to start.*")
    F.card_image(m, F.card("smart-dips"), "10 alerts free", "look-down", 3)


def c08(c, raw, kit):
    """A hook people feel: bought the top again? Then the fix."""
    m = F.Image_(c, raw, 0); headline(m, "Bought the top\n*again?*")
    big_dippy(c, raw, 0, "surprise", 1500, 0.5)
    T.put(c, K.rotated(T.price_card(960), -5), W / 2, 1150)
    m = F.Image_(c, raw, 1); headline(m, "Set a buy zone\n*instead.*")
    F.card_image(m, F.card("plan"), "Buy at $206 – $218", "look-down", 3)
    m = F.Image_(c, raw, 2); headline(m, "Dippy says\n*when.*")
    lock_phone(c, raw, 2)


def c09(c, raw, kit):
    """The Apple ecosystem, the way featured apps show it: iPhone, wrist, Lock Screen."""
    m = F.Image_(c, raw, 0); headline(m, "Your stocks,\n*at a glance.*")
    F.phone_image(m, kit, "iphone-home", ["+17.7% this year"], "look-down-left", -3)
    m = F.Image_(c, raw, 1); headline(m, "On your\n*wrist.*")
    watch(c, kit, 1, angle=4)
    E.perch_on(c, raw, "look-down", (W + W / 2, 1900), (720, 1250), 4, along=0.2, height=DIPPY)
    m = F.Image_(c, raw, 2); headline(m, "Alerts\n*everywhere.*")
    lock_phone(c, raw, 2)


def c10(c, raw, kit):
    """Owlfolio's own edge: the anonymous crowd, where it buys and how it feels."""
    m = F.Image_(c, raw, 0); headline(m, "Where is\n*everyone buying?*", 176)
    F.card_image(m, F.card("crowd-dips"), "284 investors", "look-down", -3)
    m = F.Image_(c, raw, 1); headline(m, "Scared\n*or greedy?*")
    F.card_image(m, F.card("crowd-conviction"), None, "surprise", 3)
    m = F.Image_(c, raw, 2); headline(m, "Buy with\n*the flock.*")
    F.card_image(m, F.card("crowd-vote"), "All anonymous", "look-down-left", -3)


CONCEPTS = [
    ("01-buy-the-dip-with-a-plan", "Buy the dip. With a plan.", c01),
    ("02-one-sentence", "You pick. Dippy watches. You buy.", c02),
    ("03-numbers", "Three numbers", c03),
    ("04-meet-dippy", "Meet Dippy", c04),
    ("05-the-dip-line", "The dip, one line", c05),
    ("06-where-you-look", "Lock Screen, Island, wrist", c06),
    ("07-calm-and-private", "Calm and private", c07),
    ("08-bought-the-top", "Bought the top again?", c08),
    ("09-ecosystem", "iPhone, Watch, everywhere", c09),
    ("10-the-flock", "The flock", c10),
]


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    kit = F.Kit(raw)
    icon = Image.open(Path(__file__).resolve().parents[2] / "App/Assets.xcassets/AppIcon.appiconset/Icon.png")
    current = [Image.open(Path(__file__).resolve().parent.parent / f"AppStore/iPhone-6.9/0{i}.png").convert("RGB") for i in (1, 2, 3)]
    pages = [("Now", current)]
    for key, title, make in CONCEPTS:
        c = stage()
        make(c, raw, kit)
        shots = [c.crop((W * i, 0, W * (i + 1), H)).convert("RGB") for i in range(3)]
        folder = out / key
        folder.mkdir(exist_ok=True)
        for n, shot in enumerate(shots, 1):
            shot.save(folder / f"0{n}.png")
        pages.append((f"{key[:2]} · {title}", shots))
        print("rendered", key, flush=True)
    mocks = []
    for label, shots in pages:
        page = search(icon, shots)
        bar = Image.new("RGB", (page.width, 110), (242, 242, 247))
        ImageDraw.Draw(bar).text((48, 55), label, font=C.font(C.ROUNDED, 50, "Heavy"), fill=(0, 0, 0), anchor="lm")
        both = Image.new("RGB", (page.width, page.height + 110), (242, 242, 247))
        both.paste(bar, (0, 0))
        both.paste(page, (0, 110))
        mocks.append(both)
        name = "now" if label == "Now" else label[:2]
        both.save(out / f"search-{name}.png")
    cols = 4
    rows = math.ceil(len(mocks) / cols)
    w, h = mocks[0].width, max(p.height for p in mocks)
    sheet = Image.new("RGB", (cols * (w + 30), rows * (h + 30)), (242, 242, 247))
    for n, p in enumerate(mocks):
        sheet.paste(p, ((n % cols) * (w + 30), (n // cols) * (h + 30)))
    sheet.save(out / "overview.png")


def search(icon, shots):
    """The App Store search results with this listing's real name and subtitle."""
    page = T.search_page(icon, shots, query="stock alerts")
    d = ImageDraw.Draw(page)
    sf = lambda size, weight: C.font("/System/Library/Fonts/SFNS.ttf", size, weight)
    top = 380
    d.rectangle((262, top + 10, page.width - 250, top + 120), fill=(255, 255, 255))
    d.text((270, top + 18), "Owlfolio: Portfolio Tracker", font=sf(46, "Semibold"), fill=(0, 0, 0))
    d.text((270, top + 78), "Stock alerts from your owl", font=sf(40, "Regular"), fill=(138, 138, 142))
    return page


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
