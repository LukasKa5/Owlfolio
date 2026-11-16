"""Concept A, for real: short promises in giant type, real pieces of the app lifted out and layered instead of a
plain phone, the icon's mint dip line running through, and a small Dippy sitting in the dip, the way the icon and the
header show him. Two new opening images, then today's images from the odds on, and the landscape search asset at App
Store Connect's exact sizes in every language.

Run:  python3 Marketing/ScreenshotStudio/store_a.py Marketing/ScreenshotStudio/Raw Marketing
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import concepts as K
import editorial as E
import icon_concepts as IC
import search_trio as T

W, H = 1320, 2868
MINT, WHITE, INK = (47, 230, 160), (255, 255, 255), (10, 27, 46)

HEADLINE = {
    "en": "Never miss\n*a dip.*", "de": "Verpasse nie\n*einen Dip.*", "es": "Nunca te pierdas\n*una caída.*",
    "fr": "Ne ratez plus\n*aucune baisse.*", "it": "Non perdere\n*mai un ribasso.*", "pt-BR": "Nunca perca\n*uma queda.*",
    "ja": "押し目を\n*逃さない。*", "ko": "하락을\n*놓치지 마세요.*",
}


def dip_line(canvas, points, width=40):
    """The icon's line, its glow and its live dot, on any canvas."""
    curve = IC.smooth(points, 30)
    w, h = canvas.size
    k = 2
    mask = Image.new("L", (w // k, h // k), 0)
    ImageDraw.Draw(mask).line([(x / k, y / k) for x, y in curve], fill=255, width=max(1, round(width / k)), joint="curve")
    mask = mask.resize((w, h), Image.LANCZOS)
    halo = Image.new("RGBA", (w, h), MINT + (0,))
    halo.putalpha(mask.filter(ImageFilter.GaussianBlur(width)).point(lambda a: round(a * 0.55)))
    canvas.alpha_composite(halo)
    line = Image.new("RGBA", (w, h), MINT + (255,))
    line.putalpha(mask)
    canvas.alpha_composite(line)
    ex, ey = curve[-1]
    d = ImageDraw.Draw(canvas)
    d.ellipse((ex - width * 1.3, ey - width * 1.3, ex + width * 1.3, ey + width * 1.3), fill=MINT + (110,))
    d.ellipse((ex - width * 0.62, ey - width * 0.62, ex + width * 0.62, ey + width * 0.62), fill=WHITE)


def sit(canvas, raw, pose, x, feet, height):
    owl = C.owl_image(raw, pose, height)
    canvas.alpha_composite(owl, (round(x - owl.width / 2), round(feet - owl.height * 0.985)))


def pill(canvas, text, cx, cy, size, angle=0):
    f = C.font(C.ROUNDED, size, "Heavy")
    tw = ImageDraw.Draw(canvas).textlength(text, font=f)
    w, h = round(tw + size * 1.5), round(size * 1.8)
    tile = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=h / 2, fill=MINT + (255,))
    d.text((w / 2, h / 2), text, font=f, fill=INK, anchor="mm")
    T.put(canvas, K.rotated(tile, angle), cx, cy, shadow=150)


def opening(raw):
    """Images 1 and 2 on one canvas, so the dip line runs from the first into the second."""
    c = C.ForestStory((W, H), 2, 1500, moments=[(0.38, "sun", 130, 1250), (0.08, "sun", 395, 960)]).canvas
    # 1 · Never miss a dip: a stock falling, the line diving with it, Dippy sitting in the dip, the alert above him.
    T.headline(c, 0, HEADLINE["en"], 236, 190)
    dip_line(c, [(-40, 1180), (300, 1420), (560, 1880), (760, 2080), (980, 2060), (1200, 1780), (W + 160, 1380),
                 (W + 420, 1180), (W + 640, 1240)])
    sit(c, raw, "look-up", 820, 2090, 560)
    T.put(c, K.rotated(T.price_card(860), -4), 470, 880)
    T.put(c, K.rotated(T.card(raw, 1160), 3), W / 2 + 20, 1360)
    # 2 · Pick your buy price: the zone lifted out, big, its price as a pill; the line from 1 ends at its dot.
    T.headline(c, 1, "Pick your\n*buy price.*", 236, 190)
    zone = T.zone_card(raw, 1180)
    T.put(c, K.rotated(zone, -3), W + W / 2, 1640)
    E.perch_on(c, raw, "look-down", (W + W / 2, 1640), zone.size, -3, along=0.82, height=300)
    pill(c, "Buy at $206 – $218", W + W / 2, 2380, 74, angle=2)
    return [c.crop((W * i, 0, W * (i + 1), H)).convert("RGB") for i in range(2)]


def search_asset(raw, size, lang):
    """The landscape image App Store search shows: the promise on the left, the alert, the line and Dippy on the right."""
    w, h = size
    u = h / 2560
    stops = [(0, (22, 58, 95)), (0.45, (40, 95, 132)), (0.72, (120, 120, 140)), (1, (200, 150, 128))]
    c = C.vertical_gradient((w, h), stops)
    land = C.forest((w, round(h * 0.5)), -10 ** 9, moon=False, drop=0.1, sky=False)
    import header_daynight as HD
    land = HD.recolor(land, (1.25, 1.1, 1.08), (14, 10, 18))
    sun = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    C._light(sun, w * 0.08, h * 0.62, 110 * u, "sun", warmth=1)
    c.alpha_composite(sun)
    c.alpha_composite(land, (0, h - land.height))
    dip_line(c, [(w * 0.5, h * 0.5), (w * 0.58, h * 0.6), (w * 0.66, h * 0.8), (w * 0.76, h * 0.86), (w * 0.86, h * 0.7),
                 (w * 0.94, h * 0.36), (w * 0.965, h * 0.22)], width=round(46 * u))
    sit(c, raw, "look-up", w * 0.71, h * 0.87, round(h * 0.34))
    alert = C.lock_alert_card(raw.parent / raw.name, lang, width=round(w * 0.38))
    T.put(c, K.rotated(alert, 2), w * 0.75, h * 0.34, shadow=170)
    text = HEADLINE[lang]
    size_px = h * 0.13 if lang not in ("ja", "ko") else h * 0.11
    d = ImageDraw.Draw(c)
    font = C.lang_font(lang, size_px) if lang in ("ja", "ko") else C.font(C.ROUNDED, size_px, "Heavy")
    widest = max(d.textlength(line.replace("*", ""), font=font) for line in text.split("\n"))
    if widest > w * 0.47:
        size_px *= w * 0.47 / widest
        font = C.lang_font(lang, size_px) if lang in ("ja", "ko") else C.font(C.ROUNDED, size_px, "Heavy")
    y = h * 0.2
    for line in text.split("\n"):
        x = w * 0.06
        for k, part in enumerate(line.split("*")):
            d.text((x, y), part, font=font, fill=MINT if k % 2 else WHITE)
            x += d.textlength(part, font=font)
        y += size_px * 1.08
    return c.convert("RGB")


def main(raw, marketing):
    out = marketing / "Concepts" / "StoreA"
    out.mkdir(parents=True, exist_ok=True)
    today = marketing / "AppStore" / "iPhone-6.9"
    shots = opening(raw) + [Image.open(today / f"0{i}.png").convert("RGB") for i in range(4, 10)]
    for i, shot in enumerate(shots, start=1):
        shot.save(out / f"{i:02d}.png")
    C.contact_sheet([(f"{i:02d}", s) for i, s in enumerate(shots, 1)], out / "preview.png", height=900)
    for lang in C.LANGUAGES:
        folder = marketing / "AppStore" / "Search" / lang
        folder.mkdir(parents=True, exist_ok=True)
        for size in ((3840, 2560), (5244, 2950)):
            search_asset(raw, size, lang).save(folder / f"search-{size[0]}x{size[1]}.png", optimize=True)
        print("search", lang)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
