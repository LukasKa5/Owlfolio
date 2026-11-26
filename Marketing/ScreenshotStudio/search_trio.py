"""The first three iPhone screenshots, made for App Store search, where people decide in about a second and see the
three side by side at a third of their size. What the apps with the most organic downloads do there (Duolingo,
Robinhood, Finch, Headspace, Copilot): a promise of three to five words, type big enough to read in the results,
one product moment per image filling the frame, the character people see in the icon, and the three reading as one
picture or one sentence.

Each concept renders its three images and a mock of the search results page at an iPhone's real size, next to
today's first three, to judge them the way people meet them.

Run:  python3 Marketing/ScreenshotStudio/search_trio.py Marketing/ScreenshotStudio/Raw Marketing/Concepts/Search
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import concepts as K
import editorial as E
import playful as P

W, H = 1320, 2868
GAP = 66                 # the space the App Store leaves between screenshots, at this scale
FOREST = 1500
MINT, WHITE, INK = P.MINT, P.WHITE, P.INK
LOSS = (255, 99, 92)

# The first three moments of the set's day: sunrise, morning, the low midday sun.
MOMENTS = [(0.38, "sun", 140, 1830), (0.08, "sun", 470, 1080), (0.0, "sun", 1150, 1040)]


def backdrop():
    return C.ForestStory((W, H), 3, FOREST, moments=MOMENTS).canvas


def headline(canvas, i, text, size=200, top=170):
    return K.text_lines(canvas, text, W * i + W / 2, top, size, WHITE, MINT, max_width=W * 0.9)


def face(raw, height):
    """Dippy as the icon shows him: his face, eyes and beak big."""
    return C.owl_image(raw, "idle", height)


def rise(canvas, raw, pose, cx, height, visible):
    owl = C.owl_image(raw, pose, height)
    C.paste_clipped(canvas, owl, round(cx - owl.width / 2), round(canvas.height - owl.height * visible))


def put(canvas, layer, cx, cy, shadow=190):
    C.shadowed(canvas, layer, cx - layer.width / 2, cy - layer.height / 2, blur=70, offset=44, opacity=shadow)


def card(raw, width):
    return C.lock_alert_card(raw, "en", width=width)


def price_card(width, symbol="NVDA", price="$211.38", change="▼ 8.2% this week"):
    """A stock falling, drawn like the app's own cards: white, rounded, a red line diving."""
    k = width / 412
    h = round(150 * k)
    image = Image.new("RGBA", (width, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(image)
    d.rounded_rectangle((0, 0, width - 1, h - 1), radius=round(30 * k), fill=(255, 255, 255, 250))
    d.text((24 * k, 22 * k), symbol, font=C.font(C.ROUNDED, 30 * k, "Heavy"), fill=INK)
    d.text((24 * k, 64 * k), price, font=C.font(C.ROUNDED, 40 * k, "Bold"), fill=INK)
    d.text((24 * k, 112 * k), change, font=C.font(C.ROUNDED, 20 * k, "Bold"), fill=(214, 60, 52))
    pts = [(230, 40), (255, 48), (275, 44), (300, 70), (318, 64), (340, 98), (362, 92), (386, 122)]
    big = Image.new("L", (width * 2, h * 2), 0)
    ImageDraw.Draw(big).line([(x * k * 2, y * k * 2) for x, y in pts], fill=255, width=round(7 * k * 2), joint="curve")
    line = Image.new("RGBA", image.size, LOSS + (255,))
    line.putalpha(big.resize(image.size, Image.LANCZOS))
    image.alpha_composite(line)
    return image


def zone_card(raw, width):
    """The buy zone from the plan screen, as a card."""
    get, _ = K.screens(raw)
    return K.piece(get("iphone-plan"), (60, 1756, 1260, 2800), width, radius=60)


def chip(canvas, text, cx, y, size=58, fill=MINT, color=INK):
    d = ImageDraw.Draw(canvas)
    f = C.font(C.ROUNDED, size, "Heavy")
    w = d.textlength(text, font=f) + size * 1.4
    h = size * 1.75
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle((cx - w / 2, y, cx + w / 2, y + h), radius=h / 2, fill=fill + (255,))
    C.shadowed(canvas, layer.crop((0, 0, *canvas.size)), 0, 0, blur=20, offset=12, opacity=110)
    d.text((cx, y + h / 2), text, font=f, fill=color, anchor="mm")


def frames(canvas):
    return [canvas.crop((W * i, 0, W * (i + 1), H)).convert("RGB") for i in range(3)]


# --- A · One promise per image --------------------------------------------------------------------------------------

def big_and_bold(raw):
    """Three short promises in giant type; one huge product moment each; Dippy's face, as in the icon, in the first."""
    c = backdrop()
    # 1 · Dippy's face rises from the bottom, eyes on the alert above him.
    headline(c, 0, "Never miss\n*a dip.*", 230)
    rise(c, raw, "look-up", W / 2, 2200, 0.5)
    alert = K.rotated(card(raw, 1180), -3)
    put(c, alert, W / 2, 1330)
    # 2 · Your price: the buy zone, huge.
    headline(c, 1, "Pick your\n*buy price.*", 230)
    zone = K.rotated(zone_card(raw, 1220), 3)
    put(c, zone, W + W / 2, 1700)
    E.perch_on(c, raw, "look-down", (W + W / 2, 1700), zone_card(raw, 1220).size, 3, along=0.8, height=330)
    # 3 · Calm: the promises people care about, big.
    headline(c, 2, "Sleep well.\n*Dippy watches.*", 200)
    for k, text in enumerate(["No login", "No ads", "Any broker"]):
        chip(c, text, 2 * W + W / 2, 760 + k * 170, size=70)
    rise(c, raw, "idle", 2 * W + W / 2, 1900, 0.62)
    return frames(c)


# --- B · One sentence, one line across all three -------------------------------------------------------------------

def the_dip(raw):
    """The icon's mint line runs across all three images as one stock: falling in the first, Dippy sitting in the
    dip in the second, rising to its live dot in the third. The words read as one sentence."""
    wide = W * 3 + GAP * 2
    c = Image.new("RGBA", (wide, H))
    bg = backdrop()
    for i in range(3):
        c.paste(bg.crop((W * i, 0, W * (i + 1), H)), (i * (W + GAP), 0))
    gx = lambda i, x: i * (W + GAP) + x
    # The line: high on the left, deep in the middle, rising on the right to its dot.
    pts = [(gx(0, -40), 1150), (gx(0, 420), 1250), (gx(0, 900), 1560), (gx(0, 1250), 1900), (gx(1, 260), 2120),
           (gx(1, 660), 2160), (gx(1, 1060), 2110), (gx(2, 120), 1840), (gx(2, 520), 1380), (gx(2, 900), 1000), (gx(2, 1100), 860)]
    curve = __import__("icon_concepts").smooth(pts, 30)
    k = 2
    mask = Image.new("L", (wide // k, H // k), 0)
    ImageDraw.Draw(mask).line([(x / k, y / k) for x, y in curve], fill=255, width=round(46 / k), joint="curve")
    mask = mask.resize((wide, H), Image.LANCZOS)
    halo = Image.new("RGBA", (wide, H), MINT + (0,))
    halo.putalpha(mask.filter(ImageFilter.GaussianBlur(40)).point(lambda a: round(a * 0.6)))
    c.alpha_composite(halo)
    line = Image.new("RGBA", (wide, H), MINT + (255,))
    line.putalpha(mask)
    c.alpha_composite(line)
    ex, ey = curve[-1]
    d = ImageDraw.Draw(c)
    d.ellipse((ex - 58, ey - 58, ex + 58, ey + 58), fill=MINT + (110,))
    d.ellipse((ex - 28, ey - 28, ex + 28, ey + 28), fill=WHITE)
    # 1 · Stocks dip: the falling stock.
    K.text_lines(c, "Stocks dip.", gx(0, W / 2), 230, 220, WHITE, MINT, max_width=W * 0.9)
    pc = K.rotated(price_card(1180), -3)
    put(c, pc, gx(0, W / 2), 2250)
    # 2 · Dippy sits in the dip, big, as in the icon.
    K.text_lines(c, "*Dippy* waits\nfor your price.", gx(1, W / 2), 230, 190, WHITE, MINT, max_width=W * 0.9)
    owl = face(raw, 1250)
    c.alpha_composite(owl, (round(gx(1, 660) - owl.width / 2), round(2150 - owl.height * 0.985)))
    # 3 · You buy low: the alert.
    K.text_lines(c, "You buy\n*the dip.*", gx(2, W / 2), 230, 220, WHITE, MINT, max_width=W * 0.9)
    alert = K.rotated(card(raw, 1220), 3)
    put(c, alert, gx(2, W / 2), 2330)
    return [c.crop((i * (W + GAP), 0, i * (W + GAP) + W, H)).convert("RGB") for i in range(3)]


# --- C · The phone, huge, Dippy's face on top ----------------------------------------------------------------------

def hero_phone(raw):
    """The classic that converts best for utilities: the real screen, very big and cropped by the bottom edge, so
    the content reads in search; Dippy's face rising behind each phone like on the icon."""
    get, rawf = K.screens(raw)
    c = backdrop()
    shots = [("Buy the dip.\n*Never miss it.*", get("iphone-home"), "look-up"),
             ("Set your\n*buy zone.*", get("iphone-plan"), "look-down"),
             ("Get alerted\n*instantly.*", rawf("scene-lock").convert("RGB"), "surprise")]
    for i, (text, screen, pose) in enumerate(shots):
        headline(c, i, text, 190)
        phone = K.phone(screen, 2400)
        x, top = W * i + W / 2 - phone.width / 2, 1000
        owl = C.owl_image(raw, pose, 600)
        c.alpha_composite(owl, (round(W * i + W / 2 - owl.width / 2), round(top - owl.height * 0.5)))
        C.shadowed(c, phone, x, top, blur=70, offset=40, opacity=170)
        if i == 2:
            put(c, card(raw, 1220), W * i + W / 2, top + 900)
    return frames(c)


# --- The search results page ---------------------------------------------------------------------------------------

def rounded(image, size, radius=0.2237):
    image = image.convert("RGBA").resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4, size * 4), radius=size * 4 * radius, fill=255)
    image.putalpha(mask.resize((size, size), Image.LANCZOS))
    return image


def search_page(icon, shots, query="stock alerts"):
    """App Store search results on an iPhone, at its real size in points × 3."""
    w, h = 1179, 1500
    page = Image.new("RGB", (w, h), (255, 255, 255))
    d = ImageDraw.Draw(page)
    sf = lambda size, weight: C.font("/System/Library/Fonts/SFNS.ttf", size, weight)
    d.text((48, 60), "Search", font=sf(102, "Bold"), fill=(0, 0, 0))
    d.rounded_rectangle((48, 210, w - 48, 318), radius=36, fill=(238, 238, 240))
    d.text((120, 264), query, font=sf(52, "Regular"), fill=(0, 0, 0), anchor="lm")
    d.ellipse((66, 246, 100, 280), outline=(140, 140, 146), width=6)
    top = 380
    ic = rounded(icon, 190)
    page.paste(ic, (48, top), ic)
    d.text((270, top + 18), "Owlfolio: Stock Price Alerts", font=sf(46, "Semibold"), fill=(0, 0, 0))
    d.text((270, top + 78), "Buy the Dip, Track Your Stocks", font=sf(40, "Regular"), fill=(138, 138, 142))
    d.text((270, top + 132), "★★★★★  4.9", font=sf(34, "Regular"), fill=(138, 138, 142))
    d.rounded_rectangle((w - 230, top + 50, w - 48, top + 140), radius=45, fill=(238, 238, 240))
    d.text((w - 139, top + 95), "Get", font=sf(46, "Bold"), fill=(0, 122, 255), anchor="mm")
    sw = (w - 96 - 2 * 22) // 3
    sh = round(sw * H / W)
    for i, shot in enumerate(shots):
        tile = shot.convert("RGBA").resize((sw, sh), Image.LANCZOS)
        mask = Image.new("L", tile.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw - 1, sh - 1), radius=34, fill=255)
        tile.putalpha(mask)
        page.paste(tile, (48 + i * (sw + 22), top + 250), tile)
    return page.crop((0, 0, w, top + 250 + sh + 60))


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    icon = Image.open(Path(__file__).resolve().parents[2] / "App/Assets.xcassets/AppIcon.appiconset/Icon.png")
    today = [Image.open(Path(__file__).resolve().parent.parent / f"AppStore/iPhone-6.9/0{i}.png") for i in (1, 2, 3)]
    concepts = [("Today", today), ("A · One promise each", big_and_bold(raw)), ("B · The dip, one line", the_dip(raw)),
                ("C · Big phone", hero_phone(raw))]
    pages = []
    for label, shots in concepts:
        key = label.split(" ")[0]
        if key != "Today":
            (out / key).mkdir(exist_ok=True)
            for i, shot in enumerate(shots, start=1):
                shot.save(out / key / f"0{i}.png")
        page = search_page(icon, shots)
        bar = Image.new("RGB", (page.width, 110), (242, 242, 247))
        ImageDraw.Draw(bar).text((48, 55), label, font=C.font(C.ROUNDED, 56, "Heavy"), fill=(0, 0, 0), anchor="lm")
        both = Image.new("RGB", (page.width, page.height + 110), (242, 242, 247))
        both.paste(bar, (0, 0))
        both.paste(page, (0, 110))
        both.save(out / f"search-{key}.png")
        pages.append(both)
    sheet = Image.new("RGB", (sum(p.width + 30 for p in pages), max(p.height for p in pages)), (242, 242, 247))
    x = 0
    for p in pages:
        sheet.paste(p, (x, 0))
        x += p.width + 30
    sheet.save(out / "search-all.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
