"""App icon directions built from the header video's own pieces: its skies, its firs, its moon and sun, and Dippy, so
the icon, the header and the screenshots read as one world on the App Store page and on the Home Screen.

Run:  python3 Marketing/ScreenshotStudio/icon_scenes.py Marketing/ScreenshotStudio/Raw Marketing/Concepts/IconScenes
"""

import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C

S = 1024
SKY = C.HEADER_SKIES


def sky(name, size=S):
    return C.vertical_gradient((size, size), SKY[name])


def stars(canvas, count=40, seed=3, top=0.6):
    rng = random.Random(seed)
    d = ImageDraw.Draw(canvas)
    for _ in range(count):
        x, y, r = rng.uniform(0, S), rng.uniform(0, S * top), rng.choice([2.5, 3.5, 4.5])
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, rng.randint(90, 200)))


def land(canvas, tint, height=560, gap=None, seed_shift=0):
    layer = C.forest((S, height), gap if gap else -10 ** 9, moon=False, drop=0.1, front_gap=0.5 if gap else 0, sky=False)
    scale, offset = C.HEADER_LAND[tint]
    import numpy as np
    rgb = np.clip(np.asarray(layer.convert("RGB"), dtype=np.float32) * np.array(scale) + np.array(offset), 0, 255)
    tinted = Image.fromarray(rgb.astype(np.uint8), "RGB").convert("RGBA")
    tinted.putalpha(layer.getchannel("A"))
    canvas.alpha_composite(tinted, (0, S - height))


def glow(canvas, x, y, r, color=(255, 236, 190, 110), reach=2.6):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse((x - r * reach, y - r * reach, x + r * reach, y + r * reach), fill=color)
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(r * 0.9)))


def moon(canvas, x, y, r):
    if r > 120:
        glow(canvas, x, y, r, (255, 236, 190, 70), reach=1.18)
    else:
        glow(canvas, x, y, r)
    C.full_moon(canvas, x, y, r)


def sun(canvas, x, y, r, warm=0.0):
    glow(canvas, x, y, r, (255, round(240 - 60 * warm), round(200 - 100 * warm), 150), reach=3.4)
    color = (255, round(248 - 50 * warm), round(226 - 110 * warm))
    C.aa_shapes(canvas, lambda d, k: d.ellipse(((x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k), fill=255), color)


def owl(raw, pose, height):
    return C.owl_image(raw, pose, height)


def peek(canvas, raw, pose, height, visible, cx=S / 2):
    o = owl(raw, pose, height)
    canvas.alpha_composite(o, (round(cx - o.width / 2), round(S - o.height * visible)))


# --- Directions ----------------------------------------------------------------------------------------------------

def header(raw):
    """1 · The header in a square: Dippy rising from the forest at night, the moon over his shoulder."""
    c = sky("night")
    stars(c)
    moon(c, 780, 230, 74)
    land(c, "night", 640, gap=S / 2)
    peek(c, raw, "idle", 820, 0.74)
    return c


def halo(raw):
    """2 · Moon halo: a big full moon right behind Dippy's head, like a halo; the firs low on both sides."""
    c = sky("night")
    stars(c, 30)
    moon(c, 512, 470, 270)
    land(c, "night", 420, gap=S / 2)
    peek(c, raw, "look-up", 820, 0.62)
    return c


def day_night(raw):
    """3 · Day and night: teal day with the sun on the left, the starry night with the moon on the right, Dippy
    keeping watch where they meet. The whole App Store story in one icon."""
    day, night = sky("day"), sky("night")
    stars(night, 50)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).polygon([(S * 0.58, 0), (S, 0), (S, S), (S * 0.42, S)], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(60))
    c = Image.composite(night, day, mask)
    sun(c, 200, 250, 70)
    moon(c, 820, 230, 62)
    left, right = Image.new("RGBA", (S, S), (0, 0, 0, 0)), Image.new("RGBA", (S, S), (0, 0, 0, 0))
    land(left, "day", 520, gap=S / 2)
    land(right, "night", 520, gap=S / 2)
    c.alpha_composite(Image.composite(right, left, mask))
    peek(c, raw, "idle", 760, 0.72)
    return c


def eyes_in_dark(raw):
    """4 · Eyes in the dark: the night forest, and only Dippy's golden eyes and beak shining out of it."""
    c = sky("night")
    stars(c, 46, top=0.55)
    moon(c, 820, 200, 56)
    land(c, "night", 700)
    o = owl(raw, "idle", 980).convert("RGBA")
    import numpy as np
    a = np.asarray(o, dtype=np.float32)
    rgb, alpha = a[..., :3], a[..., 3]
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    light = (rgb.mean(axis=2) > 150) & (sat < 60)
    shade = np.array([14, 34, 50], dtype=np.float32)
    rgb[light] = shade + (rgb[light] - 150) * 0.06
    o = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha]).astype(np.uint8), "RGBA")
    x, y = round(S / 2 - o.width / 2), round(S - o.height * 0.86)
    # A warm glow behind each eye, so they shine.
    for ex in (S / 2 - o.width * 0.155, S / 2 + o.width * 0.155):
        glow(c, ex, y + o.height * 0.36, o.width * 0.1, (255, 190, 60, 110), reach=2.2)
    c.alpha_composite(o, (x, y))
    return c


def treetop(raw):
    """5 · On the treetop: Dippy perched on the tallest fir in front of a big moon, the classic night-watch shape."""
    c = sky("night")
    stars(c, 40)
    moon(c, 560, 430, 250)
    land(c, "night", 360)
    d = Image.new("L", (S * 2, S * 2), 0)
    dd = ImageDraw.Draw(d)
    x, top, base = 512, 560, S + 40
    for tier in range(4):
        t = top + tier * 110
        dd.polygon([(x * 2, t * 2), ((x + 90 + tier * 55) * 2, (t + 230) * 2), ((x - 90 - tier * 55) * 2, (t + 230) * 2)], fill=255)
    dd.rectangle(((x - 20) * 2, (top + 400) * 2, (x + 20) * 2, base * 2), fill=255)
    fir = Image.new("RGBA", (S, S), (10, 22, 38, 255))
    fir.putalpha(d.resize((S, S), Image.LANCZOS))
    c.alpha_composite(fir)
    o = owl(raw, "idle", 380)
    c.alpha_composite(o, (round(x - o.width / 2), round(top + 30 - o.height)))
    return c


def sunrise(raw):
    """6 · Sunrise: the header's warm dawn, the sun just up behind Dippy, his eyes on the new day."""
    c = sky("dusk")
    sun(c, 512, 600, 190, warm=0.9)
    land(c, "dusk", 520, gap=S / 2)
    peek(c, raw, "look-up", 820, 0.66)
    return c


def peekaboo(raw):
    """7 · Night watch, close: Dippy's head over the bottom edge, eyes and beak big enough to read on any Home Screen,
    the header's night sky and moon above him."""
    c = sky("night")
    stars(c, 36, top=0.45)
    moon(c, 790, 210, 70)
    land(c, "night", 380)
    peek(c, raw, "idle", 1500, 0.56)
    return c


def day_watch(raw):
    """8 · Day watch: the same close-up in the header's teal day, the sun high and soft. Brighter on the App Store."""
    c = sky("day")
    sun(c, 790, 210, 74)
    land(c, "day", 380)
    peek(c, raw, "idle", 1500, 0.56)
    return c


DIRECTIONS = [
    ("1 · The Header", header), ("2 · Moon Halo", halo), ("3 · Day & Night", day_night), ("4 · Eyes in the Dark", eyes_in_dark),
    ("5 · On the Treetop", treetop), ("6 · Sunrise", sunrise), ("7 · Night Watch", peekaboo), ("8 · Day Watch", day_watch),
]


def rounded(image, size):
    image = image.resize((size, size), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4, size * 4), radius=size * 4 * 0.2237, fill=255)
    image.putalpha(mask.resize((size, size), Image.LANCZOS))
    return image


def home_screen(icon, poster):
    """The icon among the Home Screen's grid, at real size, on a calm wallpaper, to judge it the way people will."""
    w, h = 1290, 560
    bg = Image.new("RGB", (w, h), (32, 40, 56))
    bg.paste(C.vertical_gradient((w, h), [(0, (58, 72, 110)), (1, (120, 92, 120))]).convert("RGB"))
    neighbours = [(255, 255, 255), (60, 200, 90), (255, 160, 40), (40, 140, 255), (240, 70, 90), (130, 90, 230), (30, 30, 30)]
    size, gap = 180, 66
    for i in range(6):
        x = 60 + i * (size + gap - 30)
        tile = rounded(icon, size) if i == 2 else rounded(Image.new("RGB", (S, S), neighbours[i]), size)
        bg.paste(tile, (x, 80), tile)
    big = rounded(icon, 260)
    bg.paste(big, (w - 320, 250), big)
    return bg


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    made = []
    for label, make in DIRECTIONS:
        image = make(raw).convert("RGB")
        image.save(out / f"{label.split(' · ')[0]}.png")
        made.append((label, image))
    # One board: each icon large, at Home Screen size, and tiny (Settings, Spotlight).
    col, width = 330, 330 * 4
    sheet = Image.new("RGB", (width, 2 * 520), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for i, (label, image) in enumerate(made):
        cx, top = (i % 4) * col + col // 2, (i // 4) * 520
        big = rounded(image, 260)
        sheet.paste(big, (cx - 130, top + 30), big)
        for k, (sz, dx) in enumerate([(120, -95), (60, 35), (40, 105)]):
            t = rounded(image, sz)
            sheet.paste(t, (cx + dx - (0 if k else 0), top + 330 + (120 - sz) // 2), t)
        d.text((cx, top + 470), label, font=C.font(C.ROUNDED, 30, "Bold"), fill=(0, 0, 0), anchor="ma")
    sheet.save(out / "icons.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
