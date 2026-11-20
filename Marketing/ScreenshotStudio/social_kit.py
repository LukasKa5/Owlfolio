"""Owlfolio's social kit: the app icon as the hero, in the App Store set's forest with its whole day in every image (sun and
teal day on the left, dusk glowing over the trees, starry night and moon on the right), with the app's mint price
line running through everything, so a post, a story, a banner and the App Store page read as one brand.

  - A seven-slide Instagram / LinkedIn carousel (1080 × 1350) drawn as one panorama: the forest and the price line run
    on across every swipe, the line dips into a buy zone where the alert fires, and ends at the icon.
  - Stories and a Reel / TikTok cover (1080 × 1920), content kept clear of the networks' top and bottom bars.
  - A square launch post (1080 × 1080) and a landscape one for X, Threads and LinkedIn (1600 × 900).
  - The profile picture (the icon itself), banners for X, LinkedIn, YouTube and Facebook in English and German, and
    Instagram highlight covers.

Run:  python3 Marketing/ScreenshotStudio/social_kit.py Marketing/ScreenshotStudio/Raw Marketing/Social/Owlfolio
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import compose as C
import concepts as K
import editorial as E
import final_cards as F

MINT, WHITE, INK, SOFT = (47, 230, 160), (255, 255, 255), (10, 27, 46), (190, 206, 220)
ROOT = Path(__file__).resolve().parents[2]
ICON = Image.open(ROOT / "App/Assets.xcassets/AppIcon.appiconset/Icon.png").convert("RGB")


# --- Pieces -----------------------------------------------------------------------------------------------------------

def icon_tile(size, rim=True):
    """The app icon at `size`, in Apple's rounded square, with a fine light rim so it lifts off the night."""
    k = 4
    image = ICON.resize((size, size), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (size * k, size * k), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * k - 1, size * k - 1), radius=size * k * 0.2237, fill=255)
    image.putalpha(mask.resize((size, size), Image.LANCZOS))
    if rim:
        edge = Image.new("L", (size * k, size * k), 0)
        w = max(2, round(size * 0.006)) * k
        ImageDraw.Draw(edge).rounded_rectangle((0, 0, size * k - 1, size * k - 1), radius=size * k * 0.2237, outline=255, width=w)
        layer = Image.new("RGBA", (size, size), (255, 255, 255, 0))
        layer.putalpha(edge.resize((size, size), Image.LANCZOS).point(lambda a: a * 70 // 255))
        image.alpha_composite(layer)
    return image


def hero_icon(canvas, cx, cy, size, glow=True):
    """The icon as the star of the image: a mint and moonlight halo behind it, a deep soft shadow under it."""
    if glow:
        pad = size
        halo = Image.new("RGBA", (size + pad * 2, size + pad * 2), (0, 0, 0, 0))
        d = ImageDraw.Draw(halo)
        c = (size + pad * 2) / 2
        d.ellipse((c - size * 0.95, c - size * 0.95, c + size * 0.95, c + size * 0.95), fill=(255, 236, 190, 46))
        d.ellipse((c - size * 0.7, c - size * 0.55, c + size * 0.7, c + size * 0.85), fill=MINT + (40,))
        halo = halo.filter(ImageFilter.GaussianBlur(size * 0.22))
        canvas.alpha_composite(halo, (round(cx - c), round(cy - c)))
    tile = icon_tile(size)
    C.shadowed(canvas, tile, cx - size / 2, cy - size / 2, blur=round(size * 0.09), offset=round(size * 0.07), opacity=190)


def smooth(points, samples=40):
    """A Catmull-Rom curve through the points."""
    out = []
    pts = [points[0]] + list(points) + [points[-1]]
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        for s in range(samples):
            t = s / samples
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in (0, 1)))
    out.append(points[-1])
    return out


def price_line(canvas, points, width, dot=True, fade_from=None):
    """The app's line: one weight, a soft glow, and the live dot at its end."""
    W, H = canvas.size
    curve = smooth(points)
    k = 2
    big = Image.new("L", (W * k, H * k), 0)
    ImageDraw.Draw(big).line([(x * k, y * k) for x, y in curve], fill=255, width=round(width * k), joint="curve")
    r = width * k / 2
    for x, y in (curve[0], curve[-1]):
        ImageDraw.Draw(big).ellipse((x * k - r, y * k - r, x * k + r, y * k + r), fill=255)
    mask = big.resize((W, H), Image.LANCZOS)
    if fade_from is not None:
        # The line starts out of nothing on the left, so it seems to come from earlier days.
        x0, x1 = fade_from
        ramp = Image.new("L", (W, H), 255)
        rd = ImageDraw.Draw(ramp)
        for x in range(int(x0), int(x1)):
            rd.line([(x, 0), (x, H)], fill=round(255 * (x - x0) / (x1 - x0)))
        rd.rectangle((0, 0, x0, H), fill=0)
        mask = ImageChops.darker(mask, ramp)
    halo = Image.new("RGBA", (W, H), MINT + (0,))
    halo.putalpha(mask.filter(ImageFilter.GaussianBlur(width * 1.1)).point(lambda a: round(a * 0.6)))
    canvas.alpha_composite(halo)
    line = Image.new("RGBA", (W, H), MINT + (255,))
    line.putalpha(mask)
    canvas.alpha_composite(line)
    if dot:
        live_dot(canvas, *curve[-1], width)
    return curve


def live_dot(canvas, x, y, width):
    ring = Image.new("RGBA", (round(width * 8), round(width * 8)), (0, 0, 0, 0))
    d = ImageDraw.Draw(ring)
    c = ring.width / 2
    d.ellipse((c - width * 2.4, c - width * 2.4, c + width * 2.4, c + width * 2.4), fill=MINT + (60,))
    d.ellipse((c - width * 1.35, c - width * 1.35, c + width * 1.35, c + width * 1.35), fill=MINT + (255,))
    d.ellipse((c - width * 0.7, c - width * 0.7, c + width * 0.7, c + width * 0.7), fill=WHITE + (255,))
    canvas.alpha_composite(ring, (round(x - c), round(y - c)))


def buy_zone(canvas, x0, x1, y0, y1, label, unit):
    """The buy zone as the app draws it: a soft mint band between two fine dashed lines, its range in a tag."""
    band = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(band)
    d.rectangle((x0, y0, x1, y1), fill=MINT + (40,))
    dash, gap = round(18 * unit), round(12 * unit)
    for y in (y0, y1):
        x = x0
        while x < x1:
            d.line([(x, y), (min(x + dash, x1), y)], fill=MINT + (210,), width=max(2, round(3 * unit)))
            x += dash + gap
    canvas.alpha_composite(band)
    tag(canvas, label, (x0 + x1) / 2, y1 + round(48 * unit), round(30 * unit))


def tag(canvas, text, x, y, size, fill=MINT, color=INK, anchor="mm"):
    """A small pill of text. `anchor` "mm" centers it on (x, y); "lb" sets its bottom left corner there."""
    f = C.font(C.ROUNDED, size, "Bold")
    d = ImageDraw.Draw(canvas)
    w, h = d.textlength(text, font=f) + size * 1.2, size * 1.75
    if anchor == "lb":
        x, y = x + w / 2, y - h / 2
    tile = Image.new("RGBA", (round(w), round(h)), (0, 0, 0, 0))
    td = ImageDraw.Draw(tile)
    td.rounded_rectangle((0, 0, tile.width - 1, tile.height - 1), radius=tile.height / 2, fill=fill if len(fill) == 4 else fill + (255,))
    td.text((tile.width / 2, tile.height / 2), text, font=f, fill=color, anchor="mm")
    canvas.alpha_composite(tile, (round(x - tile.width / 2), round(y - tile.height / 2)))
    return tile.size


def pill(canvas, text, cx, cy, size, angle=0, fill=MINT, color=INK, weight="Heavy"):
    """A big pill with a soft shadow, as on the App Store images."""
    f = C.font(C.ROUNDED, size, weight)
    tw = ImageDraw.Draw(canvas).textlength(text, font=f)
    w, h = round(tw + size * 1.5), round(size * 1.8)
    tile = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=h / 2, fill=fill + (255,) if len(fill) == 3 else fill)
    d.text((w / 2, h / 2), text, font=f, fill=color, anchor="mm")
    tile = K.rotated(tile, angle) if angle else tile
    C.shadowed(canvas, tile, cx - tile.width / 2, cy - tile.height / 2, blur=round(size * 0.5), offset=round(size * 0.3), opacity=140)


def store_pill(canvas, cx, cy, size, text="Free on the App Store"):
    """White, with a small mint download arrow: the call to action, without imitating Apple's badge."""
    f = C.font(C.ROUNDED, size, "Heavy")
    tw = ImageDraw.Draw(canvas).textlength(text, font=f)
    icon = size * 0.95
    w, h = round(tw + icon + size * 2.0), round(size * 2.0)
    tile = Image.new("RGBA", (w * 2, h * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    d.rounded_rectangle((0, 0, w * 2 - 1, h * 2 - 1), radius=h, fill=WHITE + (255,))
    # A round mint badge with a downward arrow.
    bx, by, br = (size * 0.85 + icon / 2) * 2, h, icon
    d.ellipse((bx - br, by - br, bx + br, by + br), fill=MINT + (255,))
    s = br * 0.5
    d.line([(bx, by - s), (bx, by + s * 0.75)], fill=INK, width=round(size * 0.2))
    d.line([(bx - s * 0.7, by + s * 0.1), (bx, by + s * 0.8), (bx + s * 0.7, by + s * 0.1)], fill=INK, width=round(size * 0.2), joint="curve")
    d.text((bx + br + size * 0.55 * 2, h), text, font=C.font(C.ROUNDED, size * 2, "Heavy"), fill=INK, anchor="lm")
    tile = tile.resize((w, h), Image.LANCZOS)
    C.shadowed(canvas, tile, cx - w / 2, cy - h / 2, blur=round(size * 0.6), offset=round(size * 0.35), opacity=150)
    return w, h


def text(canvas, x, y, line, size, weight="Bold", color=WHITE, anchor="ma", accent=MINT, path=C.ROUNDED):
    """One line, *highlighted* words in mint. Anchored like PIL: "ma" centers on x, "la" starts at x."""
    d = ImageDraw.Draw(canvas)
    f = C.font(path, size, weight)
    parts = line.split("*")
    width = sum(d.textlength(p, font=f) for p in parts)
    x = x - width / 2 if anchor[0] == "m" else x
    for i, part in enumerate(parts):
        d.text((x, y), part, font=f, fill=accent if i % 2 else color, anchor="la")
        x += d.textlength(part, font=f)
    return width


def fit_size(canvas, line, size, max_width, weight="Bold"):
    d = ImageDraw.Draw(canvas)
    while size > 10 and d.textlength(line.replace("*", ""), font=C.font(C.ROUNDED, size, weight)) > max_width:
        size -= 2
    return size


def headline(canvas, ox, width, lines, top, size, weight="Bold"):
    """Centered lines; the size shrinks until the widest fits 88% of the frame."""
    size = min(fit_size(canvas, l, size, width * 0.88, weight) for l in lines.split("\n"))
    y = top
    for l in lines.split("\n"):
        text(canvas, ox + width / 2, y, l, size, weight)
        y += round(size * 1.08)
    return y


def brand_row(canvas, ox, top, unit, page=None, total=None, width=1080):
    """The small brand mark every slide carries at its top: the icon, the name, and where you are in the carousel."""
    size = round(64 * unit)
    tile = icon_tile(size)
    x = ox + round(64 * unit)
    C.shadowed(canvas, tile, x, top, blur=round(8 * unit), offset=round(5 * unit), opacity=140)
    f = C.font(C.ROUNDED, round(36 * unit), "Bold")
    ImageDraw.Draw(canvas).text((x + size + round(20 * unit), top + size / 2), "Owlfolio", font=f, fill=WHITE, anchor="lm")
    if page:
        g = C.font(C.ROUNDED, round(30 * unit), "Semibold")
        ImageDraw.Draw(canvas).text((ox + width - round(64 * unit), top + size / 2), f"{page} / {total}", font=g, fill=SOFT, anchor="rm")


def owl(raw, pose, height):
    return C.owl_image(raw, pose, height)


def place_turned(canvas, layer, cx, cy, angle, shadow=180, blur=60, offset=40):
    turned = K.rotated(layer, angle) if angle else layer
    C.shadowed(canvas, turned, cx - turned.width / 2, cy - turned.height / 2, blur=blur, offset=offset, opacity=shadow)


def fitted(layer, max_w, max_h):
    k = min(max_w / layer.width, max_h / layer.height)
    return layer.resize((round(layer.width * k), round(layer.height * k)), Image.LANCZOS)


def _smoothstep(e0, e1, x):
    import numpy as np
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def world(size, count=1, forest=None, sun=None, moon=None):
    """The App Store set's world, its whole day in one image: the teal day with the sun on the left, the warm dusk
    glowing over the trees in the middle, the starry night with the full moon on the right, and the forest running
    along the bottom in each light's tint. For a carousel (`count` slides) the day runs once across all of them.
    `sun` and `moon` are (x, y, r) on the whole canvas."""
    import random
    import numpy as np
    w1, h = size
    W = w1 * count
    unit = w1 / 1320
    fh = forest or round(h * 0.38)
    s = (np.arange(W) + 0.5) / W
    day = 1 - _smoothstep(0.12, 0.5, s)
    night = _smoothstep(0.5, 0.88, s)
    dusk = 1 - day - night
    skies = dict(C.HEADER_SKIES)
    # The day a little brighter at the top than the App Store's, so it reads as day even beside the night.
    skies["day"] = [(0, (34, 112, 150)), (0.45, (52, 142, 166)), (0.78, (84, 182, 178)), (1, (110, 204, 184))]
    grads = {n: np.asarray(C.vertical_gradient((1, h), st).convert("RGB"), dtype=np.float32)[:, 0, :] for n, st in skies.items()}
    sky = (grads["day"][:, None, :] * day[None, :, None] + grads["dusk"][:, None, :] * dusk[None, :, None]
           + grads["night"][:, None, :] * night[None, :, None])
    canvas = Image.fromarray(np.clip(sky, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    # The sunset's glow, wide and low over the trees where dusk is.
    horizon = h - fh * 0.45
    glow = Image.new("RGBA", (W, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    cx = W * 0.5
    gd.ellipse((cx - W * 0.22 - w1 * 0.25, horizon - h * 0.26, cx + W * 0.22 + w1 * 0.25, horizon + h * 0.2), fill=(255, 168, 112, 120))
    canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(h * 0.09)))
    # The header's faint lines.
    lines = Image.new("RGBA", (W, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lines)
    for k in range(1, 6):
        ld.line([(0, h * 0.12 * k), (W, h * 0.12 * k)], fill=(160, 210, 230, 16), width=max(1, round(2 * unit)))
    canvas.alpha_composite(lines)
    # Stars come out as night falls.
    rng = random.Random(7)
    stars = Image.new("RGBA", (W, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(stars)
    level = _smoothstep(0.35, 0.95, night)
    for _ in range(int(60 * W / 1080 * h / 1350)):
        x, y = rng.uniform(0, W), rng.uniform(h * 0.01, h * 0.6)
        a = level[min(W - 1, int(x))]
        if a < 0.02:
            continue
        r = rng.choice([1.6, 2.2, 3.0]) * unit * 1.5
        sd.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, round(rng.randint(70, 190) * a)))
    for _ in range(int(7 * W / 1080)):
        x, y, r = rng.uniform(0, W), rng.uniform(h * 0.02, h * 0.42), rng.uniform(3.4, 4.6) * unit
        a = level[min(W - 1, int(x))]
        if a < 0.3:
            continue
        sd.ellipse((x - r * 1.8, y - r * 1.8, x + r * 1.8, y + r * 1.8), fill=(255, 255, 255, round(40 * a)))
        sd.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, round(255 * a)))
    canvas.alpha_composite(stars)
    if sun:
        x, y, r = sun
        # A golden sun: a wide soft glow, a brighter ring close in, then the disc.
        halo = Image.new("RGBA", (round(r * 16), round(r * 16)), (0, 0, 0, 0))
        c0 = halo.width / 2
        hd = ImageDraw.Draw(halo)
        hd.ellipse((c0 - r * 6, c0 - r * 6, c0 + r * 6, c0 + r * 6), fill=(255, 224, 150, 90))
        canvas.alpha_composite(halo.filter(ImageFilter.GaussianBlur(r * 2.2)), (round(x - c0), round(y - c0)))
        ring = Image.new("RGBA", halo.size, (0, 0, 0, 0))
        ImageDraw.Draw(ring).ellipse((c0 - r * 2, c0 - r * 2, c0 + r * 2, c0 + r * 2), fill=(255, 236, 170, 150))
        canvas.alpha_composite(ring.filter(ImageFilter.GaussianBlur(r * 0.6)), (round(x - c0), round(y - c0)))
        C.aa_shapes(canvas, lambda d, k: d.ellipse(((x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k), fill=255), (255, 222, 120))
    if moon:
        C._light(canvas, *moon, "moon")
    # The forest, tinted for the light above each column.
    land = C.forest((W, fh), -10 ** 9, moon=False, drop=0.1, sky=False)
    rgb = np.asarray(land.convert("RGB"), dtype=np.float32)
    tint = {n: np.clip(rgb * np.array(sc, dtype=np.float32) + np.array(o, dtype=np.float32), 0, 255) for n, (sc, o) in C.HEADER_LAND.items()}
    mixed = tint["day"] * day[None, :, None] + tint["dusk"] * dusk[None, :, None] + tint["night"] * night[None, :, None]
    layer = Image.fromarray(np.clip(mixed, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    layer.putalpha(land.getchannel("A"))
    canvas.alpha_composite(layer, (0, h - fh))
    return canvas


# --- The carousel -----------------------------------------------------------------------------------------------------

CW, CH, SLIDES = 1080, 1350, 7


def carousel(raw):
    """Seven slides as one panorama. Swipe and the forest and the line run on: the line comes in from the left,
    dips into the buy zone on slide 3 where the alert fires, wanders past the features and ends at the icon."""
    u = CW / 1320
    # One day across the swipe: the sun high over the cover, dusk glowing through the middle slides, the moon over the last.
    c = world((CW, CH), SLIDES, forest=560, sun=(150, 230, 46), moon=(CW * 6 + CW - 150, 230, 40))
    X = lambda i, x: CW * i + x

    # 1 · The cover: the icon, the name, the promise.
    hero_icon(c, CW / 2, 470, 400)
    text(c, CW / 2, 730, "Owlfolio", 128, "Heavy")
    text(c, CW / 2, 892, "Your *stock-watching* owl.", fit_size(c, "Your stock-watching owl.", 70, CW * 0.86))
    pill(c, "Swipe  →", CW / 2 + 290, 1050, 34, angle=4, fill=(12, 36, 56, 236), color=WHITE, weight="Bold")

    titles = [None, "Tell it where\nyou'd *buy.*", "Dippy *alerts* you.", "See the odds\n*before you buy.*",
              "Is the crowd\n*scared or greedy?*", "Are you beating\nthe *market?*", None]
    ends = {}
    for i, t in enumerate(titles):
        if i:
            brand_row(c, CW * i, 56, 1.0, i + 1, SLIDES)
        if t:
            ends[i] = headline(c, CW * i, CW, t, 150, 92)

    # 2, 4, 5, 6 · One card each, under its headline with room for Dippy on its top edge, above the line.
    perch = 0
    for i, key, pose, angle, width in [(1, "plan", "look-down", -3, 860), (3, "odds", "look-down", -3, 900),
                                       (4, "crowd-conviction", "look-down-left", 3, 900), (5, "matchup", "look-down", -3, 860)]:
        top = ends[i] + 70
        card = fitted(F.card(key, 1200), width, 1290 - top)
        cy = top + card.height / 2
        place_turned(c, card, X(i, CW / 2), cy, angle)

    # 3 · The alert, right above where the line dips into the zone.
    alert = C.lock_alert_card(raw, "en", width=960)
    cy = 640
    place_turned(c, alert, X(2, CW / 2), cy, 3)
    pill(c, "28 kinds of alerts", X(2, CW / 2 + 170), cy + alert.height / 2 + 120, 40, angle=-3)

    # 7 · The call: Owlfolio, the store button, and the line climbing to it; Dippy waves from the trees.
    hero_icon(c, X(6, CW / 2), 430, 400)
    text(c, X(6, CW / 2), 680, "Owlfolio", 120, "Heavy")
    pw, _ = store_pill(c, X(6, CW / 2), 900, 42)

    return [c.crop((CW * i, 0, CW * (i + 1), CH)).convert("RGB") for i in range(SLIDES)]


# --- Stories, posts -----------------------------------------------------------------------------------------------

def story_launch(raw):
    """1080 × 1920. Everything important between y 250 and 1580, clear of the story's top bar and reply field."""
    w, h = 1080, 1920
    c = world((w, h), forest=760, sun=(150, 300, 56), moon=(930, 300, 48))
    pill(c, "New on the App Store", w / 2, 360, 36, fill=(12, 36, 56, 236), color=MINT, weight="Bold")
    hero_icon(c, w / 2, 720, 500)
    text(c, w / 2, 1030, "Owlfolio", 150, "Heavy")
    text(c, w / 2, 1215, "Your *stock-watching* owl.", fit_size(c, "Your stock-watching owl.", 76, w * 0.88))
    store_pill(c, w / 2, 1500, 44)
    return c.convert("RGB")


def story_how(raw):
    """How it works, in three steps and the alert you get."""
    w, h = 1080, 1920
    c = world((w, h), forest=700, sun=(150, 300, 52), moon=(930, 300, 44))
    headline(c, 0, w, "How *Owlfolio*\nworks", 330, 110)
    steps = [("1", "Pick a stock", "Stocks and ETFs, from any broker."), ("2", "Set your buy zone", "Dippy suggests one, or pick your own."),
             ("3", "Get the tap", "The moment it dips into your zone.")]
    y = 600
    for n, title, sub in steps:
        card = Image.new("RGBA", (920, 170), (0, 0, 0, 0))
        d = ImageDraw.Draw(card)
        d.rounded_rectangle((0, 0, 919, 169), radius=44, fill=(14, 34, 56, 235), outline=(255, 255, 255, 34), width=2)
        d.ellipse((34, 39, 126, 131), fill=MINT + (255,))
        d.text((80, 85), n, font=C.font(C.ROUNDED, 52, "Heavy"), fill=INK, anchor="mm")
        d.text((158, 52), title, font=C.font(C.ROUNDED, 50, "Bold"), fill=WHITE, anchor="la")
        d.text((158, 112), sub, font=C.font(C.ROUNDED, 34, "Medium"), fill=SOFT, anchor="la")
        C.shadowed(c, card, (w - 920) / 2, y, blur=30, offset=18, opacity=120)
        y += 185
    alert = C.lock_alert_card(raw, "en", width=940)
    place_turned(c, alert, w / 2, 1290, -2)
    return c.convert("RGB")


def reel_cover(raw):
    """The Reel and TikTok cover: big, readable in the grid's 3:4 middle crop (y 240 to 1680)."""
    w, h = 1080, 1920
    c = world((w, h), forest=720, sun=(160, 330, 54), moon=(920, 330, 46))
    hero_icon(c, w / 2, 640, 380)
    headline(c, 0, w, "Your\n*stock-watching*\nowl.", 880, 124, "Heavy")
    return c.convert("RGB")


def square_launch(raw):
    w = h = 1080
    c = world((w, h), forest=380, sun=(150, 160, 42), moon=(930, 160, 36))
    hero_icon(c, w / 2, 360, 360)
    text(c, w / 2, 590, "Owlfolio is here.", 104, "Heavy")
    text(c, w / 2, 725, "Your stock-watching owl, *free* on the App Store.", fit_size(c, "Your stock-watching owl, free on the App Store.", 44, w * 0.86), "Semibold")
    return c.convert("RGB")


def landscape_launch(raw):
    """1600 × 900 for X, Threads and LinkedIn posts: the icon left, the promise right, Dippy in the trees."""
    w, h = 1600, 900
    c = world((w, h), forest=360, sun=(130, 120, 40), moon=(1470, 120, 34))
    hero_icon(c, 380, 390, 400)
    x = 680
    text(c, x, 230, "Owlfolio", 128, "Heavy", anchor="la")
    text(c, x, 400, "Your *stock-watching* owl.", 60, anchor="la")
    sw, _ = store_pill(c, 0, -400, 34)  # measure only (drawn off canvas)
    store_pill(c, x + sw / 2, 620, 34)
    return c.convert("RGB")


def poster(raw, size, store=True):
    """The icon, the name and the line about Dippy, for any other size: Pinterest pins, YouTube thumbnails, link
    previews. Side by side when the image is wide, stacked when it's tall."""
    w, h = size
    c = world(size, forest=round(h * 0.36), sun=(w * 0.12, h * 0.16, min(w, h) * 0.045), moon=(w * 0.88, h * 0.16, min(w, h) * 0.038))
    if w > h * 1.2:
        icon = round(h * 0.42)
        hero_icon(c, w * 0.27, h * 0.42, icon)
        x, room = w * 0.27 + icon * 0.68, w * 0.95 - (w * 0.27 + icon * 0.68)
        head = fit_size(c, "Owlfolio", round(h * 0.17), room, "Heavy")
        line = fit_size(c, "Your stock-watching owl.", round(h * 0.075), room)
        text(c, x, h * 0.2, "Owlfolio", head, "Heavy", anchor="la")
        text(c, x, h * 0.2 + head * 1.25, "Your *stock-watching* owl.", line, anchor="la")
        if store:
            pw, _ = store_pill(c, -9999, -9999, round(h * 0.04))
            store_pill(c, x + pw / 2, h * 0.2 + head * 1.25 + line * 2.4, round(h * 0.04))
    else:
        icon = round(w * 0.46)
        hero_icon(c, w / 2, h * 0.3, icon)
        head = fit_size(c, "Owlfolio", round(w * 0.14), w * 0.86, "Heavy")
        text(c, w / 2, h * 0.3 + icon * 0.68, "Owlfolio", head, "Heavy")
        y = h * 0.3 + icon * 0.68 + head * 1.3
        text(c, w / 2, y, "Your *stock-watching* owl.", fit_size(c, "Your stock-watching owl.", round(w * 0.072), w * 0.88))
        if store:
            store_pill(c, w / 2, y + w * 0.2, round(w * 0.04))
    return c.convert("RGB")


# --- Profiles ---------------------------------------------------------------------------------------------------------

def avatar():
    """The icon itself, full bleed: Dippy's eyes and beak stay whole in every circle crop."""
    return ICON.resize((1080, 1080), Image.LANCZOS)


def banner(raw, size, safe, title, sub=None):
    """A wide header: the icon, the name and the line about Dippy, centered in the network's safe area."""
    w, h = size
    left, top, right, bottom = safe
    sh = bottom - top
    c = world(size, forest=round(h * 0.42), sun=(w * 0.07, top + sh * 0.22, sh * 0.075), moon=(w * 0.93, top + sh * 0.22, sh * 0.065))
    icon = round(sh * 0.56)
    gap = sh * 0.12
    room = (right - left) * 0.94 - icon - gap
    head = fit_size(c, "Owlfolio", round(sh * 0.27), room, "Heavy")
    line = fit_size(c, title, round(sh * 0.12), room)
    d = ImageDraw.Draw(c)
    tw = max(d.textlength("Owlfolio", font=C.font(C.ROUNDED, head, "Heavy")), d.textlength(title.replace("*", ""), font=C.font(C.ROUNDED, line, "Bold")))
    ix = left + ((right - left) - (icon + gap + tw)) / 2
    cy = top + sh * 0.46
    hero_icon(c, ix + icon / 2, cy, icon)
    x = ix + icon + gap
    block = head * 1.2 + line
    y = cy - block / 2 - head * 0.08
    text(c, x, y, "Owlfolio", head, "Heavy", anchor="la")
    text(c, x, y + head * 1.2, title, line, anchor="la")
    return c.convert("RGB")


# Every network's profile picture: (file, network, upload size, how the network crops it).
PROFILE_SIZES = [
    ("instagram", "Instagram and Threads", 1080, "circle"), ("tiktok", "TikTok", 1080, "circle"),
    ("x", "X", 1000, "circle"), ("facebook", "Facebook", 1080, "circle"), ("youtube", "YouTube", 800, "circle"),
    ("linkedin", "LinkedIn page", 800, "square"), ("pinterest", "Pinterest", 1000, "circle"),
    ("reddit", "Reddit", 256, "circle"), ("bluesky", "Bluesky", 1000, "circle"), ("discord", "Discord", 1024, "circle"),
    ("twitch", "Twitch", 512, "circle"), ("whatsapp", "WhatsApp Business", 640, "circle"),
    ("telegram", "Telegram", 640, "circle"), ("mastodon", "Mastodon", 400, "square"),
]


def profile_night(size):
    """The alternative: the icon in its rounded square on the App Store forest's day, dusk and night, for places where
    the icon's light grey would melt into a white page."""
    big = 1080
    c = world((big, big), forest=330, sun=(250, 330, 40), moon=(830, 330, 34))
    hero_icon(c, big / 2, big / 2, 560)
    return c.convert("RGB").resize((size, size), Image.LANCZOS)


def profile_pictures(out):
    """Each network's picture, at the size it asks for, and a board that shows each one cropped as the network
    crops it, on a light and a dark page."""
    folder = out / "profile" / "pictures"
    (folder / "night").mkdir(parents=True, exist_ok=True)
    night_master = profile_night(1080)
    cells = []
    for key, name, size, crop in PROFILE_SIZES:
        icon = ICON.resize((size, size), Image.LANCZOS)
        icon.save(folder / f"{key}.png", optimize=True)
        night = night_master.resize((size, size), Image.LANCZOS)
        night.save(folder / "night" / f"{key}.png", optimize=True)
        cells.append((name, size, crop, icon, night))
    cell, cols = 300, 4
    rows = math.ceil(len(cells) / cols)
    board = Image.new("RGB", (cols * cell * 2, rows * (cell + 60)), (255, 255, 255))
    d = ImageDraw.Draw(board)
    for n, (name, size, crop, icon, night) in enumerate(cells):
        x0, y0 = (n % cols) * cell * 2, (n // cols) * (cell + 60)
        d.rectangle((x0 + cell, y0, x0 + cell * 2, y0 + cell + 60), fill=(0, 0, 0))
        for k, (image, page) in enumerate(((icon, (255, 255, 255)), (night, (0, 0, 0)))):
            t = 220
            m = Image.new("L", (t * 4, t * 4), 0)
            if crop == "circle":
                ImageDraw.Draw(m).ellipse((0, 0, t * 4 - 1, t * 4 - 1), fill=255)
            else:
                ImageDraw.Draw(m).rounded_rectangle((0, 0, t * 4 - 1, t * 4 - 1), radius=t * 4 * 0.08, fill=255)
            board.paste(image.resize((t, t), Image.LANCZOS), (x0 + k * cell + 40, y0 + 30), m.resize((t, t), Image.LANCZOS))
            d.text((x0 + k * cell + cell / 2, y0 + cell + 10), f"{name}  {size}px" if k == 0 else "night", font=C.font(C.ROUNDED, 22, "Semibold"),
                   fill=(0, 0, 0) if k == 0 else (255, 255, 255), anchor="ma")
    board.save(out / "profile" / "pictures" / "preview.png")


SYMBOLS = Path(__file__).parent / "Raw"


def highlight(symbol, scale=1.0):
    """An Instagram highlight cover: the symbol in white inside a mint-ringed navy disc, centered for the circle."""
    w, h = 1080, 1920
    c = world((w, h), forest=640, sun=(150, 330, 50), moon=(930, 330, 42))
    k = 4
    disc = Image.new("RGBA", (720 * k, 720 * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(disc)
    d.ellipse((0, 0, 720 * k - 1, 720 * k - 1), fill=(18, 44, 72, 255), outline=MINT + (255,), width=14 * k)
    disc = disc.resize((720, 720), Image.LANCZOS)
    c.alpha_composite(disc, ((w - 720) // 2, (h - 720) // 2))
    glyph = Image.open(SYMBOLS / f"symbol-{symbol}.png").convert("RGBA")
    k2 = 300 * scale / max(glyph.size)
    glyph = glyph.resize((round(glyph.width * k2), round(glyph.height * k2)), Image.LANCZOS)
    white = Image.new("RGBA", glyph.size, WHITE + (255,))
    white.putalpha(glyph.getchannel("A"))
    c.alpha_composite(white, ((w - white.width) // 2, (h - white.height) // 2))
    return c.convert("RGB")


def highlight_icon():
    w, h = 1080, 1920
    c = world((w, h), forest=640, sun=(150, 330, 50), moon=(930, 330, 42))
    hero_icon(c, w / 2, h / 2, 560)
    return c.convert("RGB")


# --- Main -------------------------------------------------------------------------------------------------------------

def main(raw, out):
    raw = Path(raw)
    out.mkdir(parents=True, exist_ok=True)
    made = []

    def save(name, image):
        path = out / f"{name}.png"
        path.parent.mkdir(parents=True, exist_ok=True)
        image.save(path)
        made.append((name, image))

    for n, slide in enumerate(carousel(raw), 1):
        save(f"carousel/{n:02d}", slide)
    save("stories/launch", story_launch(raw))
    save("stories/how-it-works", story_how(raw))
    save("stories/reel-cover", reel_cover(raw))
    save("posts/launch-square", square_launch(raw))
    save("posts/launch-landscape", landscape_launch(raw))
    save("posts/pinterest-pin", poster(raw, (1000, 1500)))
    save("posts/youtube-thumbnail", poster(raw, (1280, 720), store=False))
    save("posts/link-preview", poster(raw, (1200, 630)))
    save("profile/profile-picture", avatar())
    profile_pictures(out)
    texts = {"en": ("Your *stock-watching* owl.", "Set a buy zone. Dippy taps you when it dips."),
             "de": ("Deine *Börsen-Eule.*", "Kaufzone festlegen. Dippy meldet sich im Dip.")}
    networks = [("x-header", (1500, 500), (300, 70, 1440, 430)), ("facebook-cover", (1640, 624), (300, 120, 1340, 504)),
                ("linkedin-banner", (1584, 396), (440, 50, 1540, 346)), ("youtube-banner", (2560, 1440), (507, 509, 2053, 931))]
    for lang, (title, sub) in texts.items():
        for name, size, safe in networks:
            save(f"profile/{name}-{lang}", banner(raw, size, safe, title, sub))
    save("highlights/owlfolio", highlight_icon())
    for symbol, name, s in [("bell", "alerts", 1.0), ("person-3", "flock", 1.25), ("list-bullet", "tips", 1.0), ("plus", "new", 0.9)]:
        save(f"highlights/{name}", highlight(symbol, s))
    # A board of everything, to judge the kit as one.
    C.contact_sheet([(n.split("/")[-1], i) for n, i in made if n.startswith("carousel")], out / "preview-carousel.png", height=700)
    return made


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
