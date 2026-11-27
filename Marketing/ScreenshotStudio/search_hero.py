"""One wide search image: concepts for a landscape first iPhone screenshot. When the first screenshot is landscape,
App Store search shows it alone across the whole result instead of three small portraits, so it's the single
picture people decide on.

Size: 2868 x 1320, App Store Connect's 6.9" iPhone landscape size (also saved at 2796 x 1290 for 6.7"/6.5").
Every concept is drawn in the store set's world: the sun-driven sky (sky.py), Dippy's forest, white headlines with
mint words, Dippy as the icon draws him, the app's real screens and cards, and mint pills.

Run:  python3 Marketing/ScreenshotStudio/search_hero.py Marketing/ScreenshotStudio/Raw Marketing/Concepts/SearchHero
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import concepts as K
import editorial as E
import playful as P
import search_trio as T
import store_a as A
import final_cards as FC
import store_final as F

W, H = 2868, 1320
MINT, WHITE, INK = F.MINT, (255, 255, 255), F.INK
LEFT = 150


def stage(moment, forest=560):
    C.UNIFORM_TITLE = None
    return C.ForestStory((W, H), 1, forest, moments=[moment]).canvas


def headline(c, text, x=LEFT, top=170, size=150, center=False, sub=None):
    """Bold rounded type, white with *mint* words, left-aligned (or centered on `x`)."""
    d = ImageDraw.Draw(c)
    f = C.font(C.ROUNDED, size, "Bold")
    y = top
    for line in text.split("\n"):
        parts = line.split("*")
        width = sum(d.textlength(p, font=f) for p in parts)
        cx = x - width / 2 if center else x
        for i, part in enumerate(parts):
            d.text((cx, y), part, font=f, fill=MINT if i % 2 else WHITE)
            cx += d.textlength(part, font=f)
        y += round(size * 1.07)
    if sub:
        sf = C.font(C.ROUNDED, round(size * 0.36), "Semibold")
        sw = d.textlength(sub, font=sf)
        d.text((x - sw / 2 if center else x, y + 18), sub, font=sf, fill=(225, 236, 242))
        y += round(size * 0.36) + 30
    return y


def pill(c, text, cx, cy, size=58, angle=0):
    A.pill(c, text, cx, cy, size, angle=angle)


def phone(kit, name, height):
    return kit.phone(name, height)


def lock_phone(c, raw, cx, cy, height=1180, angle=-3, pose="look-down-left", owl=170):
    lock = Image.open(Path(raw) / "scene-lock.png").convert("RGB")
    alert = C.lock_alert_card(raw, "en", width=1236)
    layer, _ = P.lifted_layer(lock, (42, 701, 1278, 938), 72, height, 1.16, card=alert)
    x0, y0, x1, _ = P.lifted_layer.card_rect
    sitter = C.owl_image(raw, pose, owl)
    layer.alpha_composite(sitter, (round(x1 - 50 - sitter.width / 2), round(y0 + 8 - sitter.height * 0.95)))
    turned = K.rotated(layer, angle)
    C.shadowed(c, turned, cx - turned.width / 2, cy - turned.height / 2, blur=60, offset=40, opacity=170)


def place(c, raw, layer, cx, cy, angle, pose=None, along=0.78, owl=200, shadow=170):
    T.put(c, K.rotated(layer, angle) if angle else layer, cx, cy, shadow=shadow)
    if pose:
        E.perch_on(c, raw, pose, (cx, cy), layer.size, angle, along=along, height=owl)


def alert_card(raw, width):
    return C.lock_alert_card(raw, "en", width=width)


def watch(kit, height):
    return C.Bezel("watch-series-11").device(P.watch_home(kit.rawf), height)[0]


def zone_line(c, pts, top, bottom, x0=0, x1=W):
    layer = Image.new("RGBA", c.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rectangle((x0, top, x1, bottom), fill=MINT + (40,))
    for y in (top, bottom):
        for x in range(round(x0), round(x1), 64):
            d.line([(x, y), (x + 36, y)], fill=MINT + (190,), width=5)
    c.alpha_composite(layer)
    glow = Image.new("RGBA", c.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).line(pts, fill=MINT + (170,), width=60, joint="curve")
    c.alpha_composite(glow.filter(ImageFilter.GaussianBlur(26)))
    ImageDraw.Draw(c).line(pts, fill=MINT + (255,), width=15, joint="curve")


# --- Concepts ---------------------------------------------------------------------------------------------------

def c01(raw, kit):
    """The promise left, the proof right: home on the phone, the alert lifted out on the lock screen."""
    c = stage((0.38, "sun", 0.03))
    end = headline(c, "Buy the dip.\n*With a plan.*", top=250, size=160, sub="Stock alerts from your owl")
    pill(c, "No login · No ads · Any broker", LEFT + 520, end + 120, 48)
    place(c, raw, phone(kit, "iphone-home", 1180), 1880, 720, -4, "look-down-left", 0.78, 190)
    lock_phone(c, raw, 2460, 760, 1120, 4)
    return c


def c02(raw, kit):
    """The dip as one picture: a price falls into the buy zone where Dippy waits, the alert lands, it bounces."""
    c = stage((0.06, "sun", 0.92), forest=500)
    pts = [(-30, 470), (380, 520), (760, 700), (1100, 900), (1320, 860), (1560, 960), (1800, 920), (2100, 700),
           (2420, 470), (2900, 330)]
    zone_line(c, pts, 860, 1040)
    headline(c, "Never miss\n*a dip.*", top=150, size=170)
    sit = C.owl_image(raw, "look-up", 300)
    C.paste_clipped(c, sit, round(1560 - sit.width / 2), round(965 - sit.height * 0.96))
    pill(c, "Buy at $206 – $218", 1000, 1130, 56, -2)
    T.put(c, K.rotated(alert_card(raw, 1150), 3), 2200, 1050)
    return c


def c03(raw, kit):
    """I'll alert you: the lock screen, the Live Activity and the watch, everywhere people already look."""
    c = stage((0.0, "sun", 0.5))
    end = headline(c, "I'll *alert* you.", top=300, size=170, sub="The second a stock reaches your price.")
    pill(c, "28 kinds of alerts", LEFT + 330, end + 110, 54)
    lock_phone(c, raw, 1820, 760, 1180, -3)
    place(c, raw, FC.card("live", 1000), 2420, 470, 3, None)
    place(c, raw, watch(kit, 640), 2460, 1010, -4, "look-down-left", 0.8, 150)
    return c


def c04(raw, kit):
    """Dippy first, the way the icon shows him: big and friendly in the middle, what he does on both sides."""
    c = stage((0.38, "sun", 0.03))
    headline(c, "Your *stock-watching* owl.", x=W / 2, top=110, size=140, center=True)
    owl = C.owl_image(raw, "wave", 1100)
    C.paste_clipped(c, owl, round(W / 2 - owl.width / 2), round(H - owl.height * 0.72))
    place(c, raw, FC.card("plan", 820), 560, 860, -4, None)
    T.put(c, K.rotated(alert_card(raw, 900), 4), 2330, 700)
    pill(c, "Buy at $206 – $218", 560, 1230, 50, -3)
    pill(c, "Free to start", 2330, 960, 50, 3)
    return c


def c05(raw, kit):
    """Three phones fanned out like a hand of cards: portfolio, plan, alert."""
    c = stage((0.06, "sun", 0.94))
    headline(c, "Track it. Plan it.\n*Buy the dip.*", top=320, size=150)
    place(c, raw, phone(kit, "new/stock", 1080), 1700, 760, 7)
    place(c, raw, phone(kit, "iphone-home", 1180), 2580, 760, -7)
    lock_phone(c, raw, 2140, 720, 1200, 0, "look-down", 190)
    return c


def c06(raw, kit):
    """One number that makes people tap: the odds it dips to your price."""
    c = stage((0.0, "sun", 0.5))
    d = ImageDraw.Draw(c)
    d.text((LEFT, 210), "65%", font=C.font(C.ROUNDED, 360, "Heavy"), fill=MINT)
    headline(c, "chance NVDA dips\nto *your price.*", top=620, size=120)
    pill(c, "Know before you wait", LEFT + 420, 1120, 52)
    place(c, raw, FC.card("odds", 760), 2080, 720, 3, "surprise", 0.18, 180)
    return c


def c07(raw, kit):
    """The Apple ecosystem, the way featured apps show it: iPhone, Apple Watch and the Lock Screen together."""
    c = stage((0.06, "sun", 0.06))
    end = headline(c, "On your iPhone.\n*On your wrist.*", top=280, size=150)
    pill(c, "Widgets · Live Activities · Apple Watch", LEFT + 560, end + 90, 46)
    place(c, raw, phone(kit, "iphone-home-widgets" if (Path(raw) / "iphone-home-widgets.png").exists() else "iphone-home", 1180), 1780, 720, -4)
    lock_phone(c, raw, 2280, 760, 1140, 3)
    place(c, raw, watch(kit, 700), 2700, 1000, -6, "look-left", 0.5, 140)
    return c


def c08(raw, kit):
    """Calm and private: the promises big, the app calm on the phone, Dippy winking."""
    c = stage((0.0, "sun", 0.5))
    headline(c, "Stock alerts that\n*stay calm.*", top=210, size=150)
    C.promises_stacked(c, LEFT + 330, 560, ["No login", "No ads", "Any broker"], unit=1.0)
    place(c, raw, phone(kit, "iphone-home", 1180), 1700, 720, -3)
    owl = C.owl_image(raw, "wink", 980)
    C.paste_clipped(c, owl, round(2420 - owl.width / 2), round(H - owl.height * 0.7))
    pill(c, "10 alerts free", 2420, 420, 56, 3)
    return c


def c09(raw, kit):
    """The header video's sunset, held: Dippy big in the middle as in the header, the alert beside him."""
    c = stage((0.3, "sun", 0.9))
    headline(c, "Dippy watches.\n*You buy the dip.*", top=230, size=140)
    owl = C.owl_image(raw, "look-right", 900)
    C.paste_clipped(c, owl, round(1500 - owl.width / 2), round(H - owl.height * 0.78))
    T.put(c, K.rotated(alert_card(raw, 1050), -3), 2280, 620)
    pill(c, "The moment it dips", 2280, 860, 54, 2)
    return c


def c10(raw, kit):
    """The flock, Owlfolio's own: where everyone is buying and how scared or greedy they are."""
    c = stage((0.0, "sun", 0.5))
    end = headline(c, "Where is everyone\n*buying the dip?*", top=280, size=140)
    pill(c, "284 investors · all anonymous", LEFT + 480, end + 100, 48)
    place(c, raw, FC.card("crowd-dips", 900), 1820, 560, -3, "look-down", 0.8, 180)
    place(c, raw, FC.card("crowd-conviction", 860), 2380, 880, 3)
    return c


def c11(raw, kit):
    """Night, like the set's last image: sleep well, Dippy is on watch, the moon up and the alert ready."""
    c = stage((1.0, "moon", 0.5))
    end = headline(c, "Sleep well.\n*I'm on watch.*", top=260, size=160)
    C.promises_stacked(c, LEFT + 330, end + 60, ["No login", "No ads", "Any broker"], unit=1.0)
    owl = C.owl_image(raw, "sleep", 1000)
    top = H - round(owl.height * 0.7)
    C.paste_clipped(c, owl, round(1700 - owl.width / 2), top)
    C.sleepy_zs(c, 1700 + 300, top - 90, unit=1.2)
    lock_phone(c, raw, 2420, 760, 1160, 3)
    return c


CONCEPTS = [
    ("01-promise-and-proof", "Buy the dip. With a plan.", c01),
    ("02-never-miss-a-dip", "Never miss a dip", c02),
    ("03-alert-everywhere", "I'll alert you", c03),
    ("04-meet-dippy", "Your stock-watching owl", c04),
    ("05-three-phones", "Track it. Plan it. Buy the dip.", c05),
    ("06-the-odds", "65% chance", c06),
    ("07-ecosystem", "iPhone and wrist", c07),
    ("08-calm-and-private", "Calm and private", c08),
    ("09-sunset-header", "Sunset, like the header", c09),
    ("10-the-flock", "Where is everyone buying?", c10),
    ("11-sleep-well", "Sleep well", c11),
]


def search_mock(icon, shot):
    """App Store search results with a landscape first screenshot: one image across the whole result."""
    w = 1179
    iw = w - 96
    ih = round(iw * H / W)
    top = 380
    page = Image.new("RGB", (w, top + 250 + ih + 60), (255, 255, 255))
    d = ImageDraw.Draw(page)
    sf = lambda size, weight: C.font("/System/Library/Fonts/SFNS.ttf", size, weight)
    d.text((48, 60), "Search", font=sf(102, "Bold"), fill=(0, 0, 0))
    d.rounded_rectangle((48, 210, w - 48, 318), radius=36, fill=(238, 238, 240))
    d.ellipse((66, 246, 100, 280), outline=(140, 140, 146), width=6)
    d.text((120, 264), "stock alerts", font=sf(52, "Regular"), fill=(0, 0, 0), anchor="lm")
    ic = T.rounded(icon, 190)
    page.paste(ic, (48, top), ic)
    d.text((270, top + 18), "Owlfolio: Portfolio Tracker", font=sf(46, "Semibold"), fill=(0, 0, 0))
    d.text((270, top + 78), "Stock alerts from your owl", font=sf(40, "Regular"), fill=(138, 138, 142))
    d.text((270, top + 132), "★★★★★  4.9", font=sf(34, "Regular"), fill=(138, 138, 142))
    d.rounded_rectangle((w - 230, top + 50, w - 48, top + 140), radius=45, fill=(238, 238, 240))
    d.text((w - 139, top + 95), "Get", font=sf(46, "Bold"), fill=(0, 122, 255), anchor="mm")
    tile = shot.convert("RGBA").resize((iw, ih), Image.LANCZOS)
    mask = Image.new("L", tile.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, iw - 1, ih - 1), radius=34, fill=255)
    tile.putalpha(mask)
    page.paste(tile, (48, top + 250), tile)
    return page


def main(raw, out, only=None):
    out.mkdir(parents=True, exist_ok=True)
    kit = F.Kit(raw)
    icon = Image.open(Path(__file__).resolve().parents[2] / "App/Assets.xcassets/AppIcon.appiconset/Icon.png")
    for key, title, make in CONCEPTS:
        if only and key[:2] not in only:
            continue
        shot = make(raw, kit).convert("RGB")
        shot.save(out / f"{key}-2868x1320.png")
        shot.resize((2796, 1290), Image.LANCZOS).save(out / f"{key}-2796x1290.png")
        page = search_mock(icon, shot)
        bar = Image.new("RGB", (page.width, 110), (242, 242, 247))
        ImageDraw.Draw(bar).text((48, 55), f"{key[:2]} · {title}", font=C.font(C.ROUNDED, 50, "Heavy"), fill=(0, 0, 0), anchor="lm")
        both = Image.new("RGB", (page.width, page.height + 110), (242, 242, 247))
        both.paste(bar, (0, 0))
        both.paste(page, (0, 110))
        both.save(out / f"search-{key[:2]}.png")
        print("rendered", key, flush=True)
    mocks = sorted(out.glob("search-*.png"))
    pages = [Image.open(p) for p in mocks]
    cols = 3
    w, h = pages[0].width, max(p.height for p in pages)
    rows = math.ceil(len(pages) / cols)
    sheet = Image.new("RGB", (cols * (w + 30), rows * (h + 30)), (242, 242, 247))
    for n, p in enumerate(pages):
        sheet.paste(p, ((n % cols) * (w + 30), (n // cols) * (h + 30)))
    sheet.save(out / "overview.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:] or None)
