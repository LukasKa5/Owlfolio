"""Ten playful App Store concepts on Dippy's own color (Hero Scale's background without the chevrons), built from what
the top apps' screenshots do today: UI pieces that pop out of the phone or float free, the mascot handling the
product, one big number, and a picture that runs on across the images. Each concept shows the set's first three
images (portfolio, the dip, the alert) from today's app, so they compare fairly.

Run:  python3 Marketing/ScreenshotStudio/store_playful.py Marketing/ScreenshotStudio/Raw Marketing
Writes Marketing/Concepts/Playful/<nn-key>.png (three images each), the images themselves, and overview.png.
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import creator_kit as K
import layout_concepts as L
import store_hero as S
import world_concepts as WC

W, H = 1320, 2868
NAVY, GREEN, MINT, AMBER = WC.NAVY, WC.GREEN, WC.MINT, WC.AMBER
TOP, SIZE = 200, 156

HEADLINES = ["Track your\n*portfolio.*", "Never miss\n*the dip.*", "I will\n*alert* you."]
SCREENS = ["home", "stock", "lock"]
# The one UI piece each story is about, cut from today's screens (x0, y0, x1, y1 at 1320 × 2868).
PIECES = [("home", (40, 372, 1280, 2150)), ("stock", (40, 380, 1280, 1690)), ("odds", (40, 1820, 1280, 2125))]
NUMBERS = [("+15.5%", "your portfolio this year"), ("65%", "chance NVDA reaches your zone"), ("24/7", "Dippy on watch")]


def background(width=W, height=H):
    """Dippy's body color, top to bottom, with a hair of grain: Hero Scale's world, nothing on it."""
    return WC.to_image(WC.grain(WC.gradient(width, height, [(0, (250, 252, 254)), (0.45, WC.BODY), (1, (228, 235, 243))]), 1.2)).convert("RGBA")


def piece(raw, n, scale=1.0, radius=78):
    name, box = PIECES[n]
    image = Image.open(raw / "store-en" / f"{name}.png").convert("RGB")
    image = S.drop_leading_zero(image).crop(box)
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, image.width - 1, image.height - 1), radius=radius, fill=255)
    out = image.convert("RGBA")
    out.putalpha(mask)
    if scale != 1:
        out = out.resize((round(out.width * scale), round(out.height * scale)), Image.LANCZOS)
    return out


def notifications(raw, scale=1.0):
    icon = Image.open(raw / "app-icon.png").convert("RGBA")
    items = [("NVDA entered your buy zone", "Now $211.38, inside $205–$217. Your plan: buy 3 shares."),
             ("MSFT is close to your sell zone", "Now $543.45, just 8% away. Ready to take some profit?"),
             ("Your daily brief is ready", "Good morning! One minute with Dippy keeps your streak alive.")]
    cards = [K.notification(icon, t, b, "now", scale=3) for t, b in items]
    if scale != 1:
        cards = [c.resize((round(c.width * scale), round(c.height * scale)), Image.LANCZOS) for c in cards]
    return cards


def hero_piece(raw, n, scale=1.0):
    """Story 3's piece is the alert itself; the others cut from the app."""
    return notifications(raw, scale)[0] if n == 2 else piece(raw, n, scale)


def tilt(image, degrees):
    return image.rotate(degrees, resample=Image.BICUBIC, expand=True)


def sticker(image, border=22):
    """A white sticker edge around a cut-out, like a sticker on a laptop."""
    pad = border * 2
    canvas = Image.new("RGBA", (image.width + pad * 2, image.height + pad * 2), (0, 0, 0, 0))
    canvas.alpha_composite(image, (pad, pad))
    edge = canvas.getchannel("A").filter(ImageFilter.MaxFilter(border * 2 + 1))
    white = Image.new("RGBA", canvas.size, (255, 255, 255, 255))
    white.putalpha(edge)
    white.alpha_composite(canvas)
    return white


def put(c, layer, x, y, blur=60, offset=36, opacity=95):
    C.shadowed(c, layer, round(x), round(y), blur=blur, offset=offset, opacity=opacity)


def owl(raw, pose, height):
    return C.owl_image(raw, pose, height)


def bubble(c, text, box, tail_x, tail_down=True, size=92):
    """A white speech bubble with the headline in it, its tail pointing at Dippy."""
    d = ImageDraw.Draw(c)
    x0, y0, x1, y1 = box
    shadow = Image.new("RGBA", c.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x0, y0 + 20, x1, y1 + 20), radius=70, fill=(20, 40, 70, 60))
    c.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(30)))
    d.rounded_rectangle(box, radius=70, fill=(255, 255, 255))
    ty = y1 if tail_down else y0
    dy = 60 if tail_down else -60
    d.polygon([(tail_x - 40, ty - 2 * (1 if tail_down else -1)), (tail_x + 40, ty), (tail_x, ty + dy)], fill=(255, 255, 255))
    f = C.font(C.ROUNDED, size, "Bold")
    lines = text.split("\n")
    total = len(lines) * size * 1.12
    y = (y0 + y1) / 2 - total / 2
    for line in lines:
        parts = line.split("*")
        width = sum(d.textlength(p, font=f) for p in parts)
        x = (x0 + x1) / 2 - width / 2
        for i, part in enumerate(parts):
            d.text((x, y), part, font=f, fill=GREEN if i % 2 else NAVY)
            x += d.textlength(part, font=f)
        y += size * 1.12


# MARK: - The concepts. Each draws image n (0, 1, 2) of its set.

def pop_out(raw, kit, n):
    """1 · Pop-Out: the phone stays small and calm; the one thing that matters bursts out of it, bigger than life,
    with Dippy standing on it."""
    c = background()
    L.headline(c, HEADLINES[n], TOP, SIZE)
    phone, _, _ = kit.phone(SCREENS[n], 1700)
    px = (W - phone.width) / 2
    put(c, phone, px, 1080)
    p = hero_piece(raw, n, 1.02 if n < 2 else 1.0)
    p = tilt(p, 3 if n % 2 else -3)
    x, y = (W - p.width) / 2, 760 if n < 2 else 1250
    put(c, p, x, y, blur=70, offset=50, opacity=120)
    o = owl(raw, "look-down-left" if n != 1 else "wings", 300)
    c.alpha_composite(o, (round(x + p.width * 0.72 - o.width / 2), round(y - o.height * 0.9)))
    return c


def dippy_holds(raw, kit, n):
    """2 · Dippy Holds It: no phone at all. Dippy, big, presents the feature like a sign held over his head."""
    c = background()
    L.headline(c, HEADLINES[n], TOP, SIZE)
    o = owl(raw, "wings", 1000)
    c.alpha_composite(o, (round((W - o.width) / 2), H - o.height - 60))
    p = hero_piece(raw, n, 0.9 if n < 2 else 1.05)
    p = tilt(p, -2 if n % 2 else 2)
    put(c, p, (W - p.width) / 2, 700 if n == 0 else 860, blur=60, offset=40, opacity=110)
    return c


def floating(raw, kit, n):
    """3 · Floating Cards: the app's cards on their own, tilted, layered, as if lifted off the screen."""
    c = background()
    L.headline(c, HEADLINES[n], TOP, SIZE)
    if n == 2:
        for i, card in enumerate(notifications(raw, 1.0)):
            card = tilt(card, [-4, 3, -2][i])
            put(c, card, (W - card.width) / 2 + [-40, 50, -20][i], 900 + i * 520, blur=50, offset=30, opacity=90)
    else:
        main = tilt(piece(raw, n, 0.95), -4)
        put(c, main, (W - main.width) / 2 - 30, 760, blur=70, offset=50, opacity=110)
        extra = piece(raw, 2, 0.62) if n == 1 else Image.open(raw / "store-en" / "home-widgets.png").convert("RGBA").crop((90, 230, 1230, 1060))
        if n == 0:
            m = Image.new("L", extra.size, 0)
            ImageDraw.Draw(m).rounded_rectangle((0, 0, extra.width - 1, extra.height - 1), radius=90, fill=255)
            extra.putalpha(m)
            extra = extra.resize((round(extra.width * 0.7), round(extra.height * 0.7)), Image.LANCZOS)
        extra = tilt(extra, 5)
        put(c, extra, W - extra.width - 40, H - extra.height - 160, blur=60, offset=40, opacity=110)
    o = owl(raw, "look-down-left", 280)
    c.alpha_composite(o, (W - o.width - 90, 620))
    return c


def zoom(raw, kit, n):
    """4 · Zoom Lens: the real phone, and a big round lens over it showing the important part up close."""
    c = background()
    L.headline(c, HEADLINES[n], TOP, SIZE)
    phone, _, _ = kit.phone(SCREENS[n], H - 900 - 64)
    px = (W - phone.width) / 2
    put(c, phone, px, 900)
    p = hero_piece(raw, n, 1.0)
    d = 820
    region = p.resize((round(p.width * d / min(p.width, p.height) * 0.9), round(p.height * d / min(p.width, p.height) * 0.9)), Image.LANCZOS)
    lens = Image.new("RGBA", (d, d), (255, 255, 255, 255))
    lens.alpha_composite(region, (round((d - region.width) / 2), round((d - region.height) / 2)))
    mask = Image.new("L", (d, d), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, d - 1, d - 1), fill=255)
    lens.putalpha(mask)
    ring = Image.new("RGBA", (d + 60, d + 60), (0, 0, 0, 0))
    ImageDraw.Draw(ring).ellipse((0, 0, d + 59, d + 59), fill=(255, 255, 255, 255))
    ImageDraw.Draw(ring).ellipse((14, 14, d + 45, d + 45), fill=MINT + (255,))
    ring.alpha_composite(lens, (30, 30))
    put(c, ring, W - ring.width - 20, 1350, blur=60, offset=40, opacity=120)
    o = owl(raw, "look-down-left", 260)
    c.alpha_composite(o, (W - o.width - 160, 1350 - o.height + 40))
    return c


def big_number(raw, kit, n):
    """5 · Big Number: one number, huge, says it before any words do; the feature sits under it, small."""
    c = background()
    d = ImageDraw.Draw(c)
    number, caption = NUMBERS[n]
    f = C.font(C.ROUNDED, 330, "Heavy")
    d.text((W / 2, 520), number, font=f, fill=GREEN, anchor="mm")
    d.text((W / 2, 760), caption, font=C.font(C.ROUNDED, 70, "Semibold"), fill=NAVY + (200,), anchor="mm")
    L.headline(c, HEADLINES[n].replace("\n", " ") if len(HEADLINES[n]) < 18 else HEADLINES[n], 880, 110)
    phone, _, _ = kit.phone(SCREENS[n], 1650)
    put(c, phone, (W - phone.width) / 2, 1230)
    o = owl(raw, "look-down-left", 280)
    c.alpha_composite(o, (round((W + phone.width) / 2 - o.width * 0.75), 1230 - o.height + 30))
    return c


def stickers(raw, kit, n):
    """6 · Stickers: the app's pieces as stickers with white edges, slapped on at angles, Dippy as a sticker too."""
    c = background()
    L.headline(c, HEADLINES[n], TOP, SIZE)
    p = sticker(hero_piece(raw, n, 0.92 if n < 2 else 1.0))
    p = tilt(p, [-6, 5, -4][n])
    put(c, p, (W - p.width) / 2, 760 if n < 2 else 1100, blur=40, offset=24, opacity=80)
    o = sticker(owl(raw, ["wave", "surprise", "wink"][n], 560), 18)
    o = tilt(o, 8)
    put(c, o, [80, W - o.width - 60, 60][n], H - o.height - 120, blur=30, offset=18, opacity=70)
    d = ImageDraw.Draw(c)
    for x, y, r in [(180, 820, 22), (1150, 900, 16), (1080, 2350, 26), (260, 2500, 14)]:
        d.regular_polygon((x, y, r), 4, rotation=45, fill=AMBER)
    return c


def speech(raw, kit, n):
    """7 · Speech Bubble: Dippy says the headline himself, in a big bubble; the phone stands beside him."""
    c = background()
    bubble(c, HEADLINES[n], (70, 150, W - 70, 620), tail_x=360, size=120)
    o = owl(raw, "wave", 520)
    c.alpha_composite(o, (120, 700))
    phone, _, _ = kit.phone(SCREENS[n], 1900)
    put(c, phone, W - phone.width - 70, 900)
    return c


def panorama_set(raw, kit):
    """8 · Panorama: one wide picture across all three images; a mint price line runs through them, dipping into a
    buy zone in the second, with each phone standing on it."""
    wide = background(W * 3, H)
    d = ImageDraw.Draw(wide)
    pts = []
    for i in range(0, W * 3 + 1, 12):
        t = i / (W * 3)
        y = 2050 - 260 * t + 420 * math.exp(-((t - 0.45) / 0.07) ** 2) + 40 * math.sin(i / 70)
        pts.append((i, y))
    zone = (2300, 2420)
    band = Image.new("RGBA", wide.size, (0, 0, 0, 0))
    ImageDraw.Draw(band).rectangle((0, zone[0], W * 3, zone[1]), fill=MINT + (60,))
    wide.alpha_composite(band)
    glow = Image.new("RGBA", wide.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).line(pts, fill=MINT + (120,), width=60, joint="curve")
    wide.alpha_composite(glow.filter(ImageFilter.GaussianBlur(25)))
    d.line(pts, fill=GREEN + (255,), width=18, joint="curve")
    images = []
    for n in range(3):
        tile = wide.crop((n * W, 0, (n + 1) * W, H))
        L.headline(tile, HEADLINES[n], TOP, SIZE)
        phone, _, _ = kit.phone(SCREENS[n], 1500)
        put(tile, phone, (W - phone.width) / 2, 820)
        if n == 1:
            note = notifications(raw, 0.9)[0]
            put(tile, note, (W - note.width) / 2, 2440, blur=40, offset=24, opacity=90)
        o = owl(raw, "look-down-left", 260)
        tile.alpha_composite(o, (round((W + phone.width) / 2 - o.width * 0.8), 820 - o.height + 30))
        images.append(tile)
    return images


def lock_moment(raw, kit, n):
    """9 · Spilling Out: the phone tilts back and its alerts, widgets or chart spill out over the top edge."""
    c = background()
    L.headline(c, HEADLINES[n], TOP, SIZE)
    phone, _, _ = kit.phone(SCREENS[n], 1900)
    phone = tilt(phone, -8)
    put(c, phone, (W - phone.width) / 2 + 60, 1050)
    if n == 2:
        for i, card in enumerate(notifications(raw, 0.92)):
            card = tilt(card, [6, -3, 4][i])
            put(c, card, 40 + i * 30, 640 + i * 300, blur=50, offset=30, opacity=100)
    else:
        p = tilt(hero_piece(raw, n, 0.7), 6)
        put(c, p, 60, 720, blur=60, offset=40, opacity=110)
    return c


def duo_cards(raw, kit, n):
    """10 · Card + Owl Row: a navy band across the middle holds the feature like a shelf, Dippy and two friends on
    top of it, the headline above: the app's own navy cards, on Dippy's white."""
    c = background()
    L.headline(c, HEADLINES[n], TOP, SIZE)
    band = Image.new("RGBA", (W, 1500), (0, 0, 0, 0))
    ImageDraw.Draw(band).rounded_rectangle((60, 0, W - 60, 1500), radius=90, fill=NAVY + (255,))
    put(c, band, 0, 1100, blur=60, offset=40, opacity=90)
    p = hero_piece(raw, n, 0.88 if n < 2 else 1.0)
    put(c, p, (W - p.width) / 2, 1250 if n < 2 else 1600, blur=40, offset=24, opacity=110)
    for i, (pose, h) in enumerate([("look-down", 230), ("wave", 300), ("wink", 230)]):
        o = owl(raw, pose, h)
        c.alpha_composite(o, (round(W / 2 + (i - 1) * 300 - o.width / 2), 1100 - o.height + 30))
    return c


CONCEPTS = [
    ("01-pop-out", "Pop-Out", pop_out),
    ("02-dippy-holds", "Dippy Holds It", dippy_holds),
    ("03-floating", "Floating Cards", floating),
    ("04-zoom", "Zoom Lens", zoom),
    ("05-big-number", "Big Number", big_number),
    ("06-stickers", "Stickers", stickers),
    ("07-speech", "Speech Bubble", speech),
    ("08-panorama", "Panorama", None),
    ("09-spilling", "Spilling Out", lock_moment),
    ("10-shelf", "Owl Shelf", duo_cards),
]


def render(raw, marketing):
    out = marketing / "Concepts" / "Playful"
    out.mkdir(parents=True, exist_ok=True)
    kit = S.Kit(raw)
    kit.lang = "en"
    rows = []
    for key, title, make in CONCEPTS:
        images = panorama_set(raw, kit) if make is None else [make(raw, kit, n) for n in range(3)]
        folder = out / key
        folder.mkdir(exist_ok=True)
        for n, image in enumerate(images, 1):
            image.convert("RGB").save(folder / f"{n:02d}.png")
        rows.append((key, title, images))
        print("rendered", key, flush=True)
    h, gap = 700, 20
    w = round(W * h / H)
    sheet = Image.new("RGB", (2 * (3 * (w + gap) + 60), 5 * (h + 110) + 40), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for i, (key, title, images) in enumerate(rows):
        ox = 30 + (i % 2) * (3 * (w + gap) + 60)
        oy = 20 + (i // 2) * (h + 110)
        d.text((ox, oy), f"{i + 1} · {title}", font=C.font(C.ROUNDED, 44, "Heavy"), fill=(0, 0, 0))
        for n, image in enumerate(images):
            t, m = L.WC.rounded(image, w, h, 22)
            sheet.paste(t, (ox + n * (w + gap), oy + 64), m)
    sheet.save(out / "overview.png")


if __name__ == "__main__":
    render(Path(sys.argv[1]), Path(sys.argv[2]))
