"""Four directions for making the icon and the App Store screenshots belong to the header video: the same skies, the
same layered firs, the same moon and the same Dippy. Each direction renders an icon, the first four iPhone screenshots
and a mock of the App Store page (header poster, icon, screenshots) to judge them side by side.

Run:  python3 Marketing/ScreenshotStudio/header_concepts.py Marketing/ScreenshotStudio/Raw Marketing/Concepts
"""

import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import concepts as K
import header_daynight as HD

W, H = 1320, 2868
WHITE = (255, 255, 255)
GOLD = (255, 196, 84)        # Dippy's eyes
CREAM = (255, 228, 170)      # the moon's glow
SEAFOAM = (128, 222, 196)    # the header's daytime horizon

SKIES = dict(HD.SKIES)
SKIES["dawn"] = [(0, (28, 34, 70)), (0.45, (66, 58, 104)), (0.76, (196, 126, 116)), (1, (236, 168, 136))]

# The land under each sky, tinted the way the header tints it.
TINTS = {"night": ((1, 1, 1), (0, 0, 0)), "dusk": ((1.25, 1.0, 1.05), (22, 6, 16)),
         "day": ((1.3, 1.6, 1.3), (8, 26, 22)), "dawn": ((1.2, 1.0, 1.1), (18, 8, 22))}

SHOTS = [
    ("iphone-home", "Track your portfolio\n*with Dippy.*"),
    ("iphone-plan", "Tell me where\n*you'd buy.*"),
    ("scene-lock", "It dipped!\n*I'll alert you.*"),
    ("iphone-odds", "See the odds\n*before you buy.*"),
]


def sky(size, name, stars=0, seed=3):
    w, h = size
    image = C.vertical_gradient(size, SKIES[name])
    if stars:
        rng = random.Random(seed)
        layer = Image.new("RGBA", size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for _ in range(stars):
            x, y, r = rng.uniform(0, w), rng.uniform(0, h * 0.55), rng.choice([2.0, 2.8, 3.8])
            d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, rng.randint(70, 190)))
        image.alpha_composite(layer)
    return image


def land(width, height, name, clearing=-10_000, front_gap=0.0):
    layer = C.forest((width, height), clearing, moon=False, drop=0.1, front_gap=front_gap, sky=False)
    scale, offset = TINTS[name]
    return HD.recolor(layer, scale, offset)


def moon(canvas, x, y, r, warm=False):
    glow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((x - r * 2.8, y - r * 2.8, x + r * 2.8, y + r * 2.8), fill=(255, 236, 190, 110))
    canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(r * 1.1)))
    C.full_moon(canvas, x, y, r)


def peeking_owl(raw, pose, height, canvas, cx, visible):
    """Dippy rising from the bottom edge the way he does in the header: only the top `visible` share shows."""
    owl = C.owl_image(raw, pose, height)
    canvas.alpha_composite(owl, (round(cx - owl.width / 2), round(canvas.height - owl.height * visible)))


# --- Screenshots ---------------------------------------------------------------------------------------------------

def phone_on(canvas, raw, name, top, height=1860, angle=0):
    get, rawf = K.screens(raw)
    screen = get(name) if name.startswith("iphone") else rawf(name).convert("RGB")
    device = K.phone(screen, height)
    if angle:
        device = K.rotated(device, angle)
    K.place(canvas, device, W / 2, top, blur=70, offset=40, opacity=170)


def strip(raw, skies, accent, stars, moon_on, owl_mode, accents=None):
    """Four screenshots as one strip, so the forest runs on from one to the next like the header's panorama."""
    n = len(SHOTS)
    canvas = Image.new("RGBA", (W * n, H))
    for i, name in enumerate(skies):
        canvas.alpha_composite(sky((W, H), name, stars=stars.get(name, 0), seed=i), (W * i, 0))
    if moon_on:
        for i, (x, y, r) in moon_on.items():
            moon(canvas, W * i + x, y, r)
    ground = 1500
    for i, name in enumerate(skies):
        piece = land(W * n, ground, name).crop((W * i, 0, W * (i + 1), ground))
        canvas.alpha_composite(piece, (W * i, H - ground))
    shots = []
    for i, (screen, text) in enumerate(SHOTS):
        frame = canvas.crop((W * i, 0, W * (i + 1), H))
        if owl_mode == "peek":
            phone_on(frame, raw, screen, 640, height=1700)
            peeking_owl(raw, ["look-up", "look-left", "surprise", "look-up"][i], 1000, frame, W / 2, 0.62)
        else:
            phone_on(frame, raw, screen, 700, height=1980)
        K.text_lines(frame, text, W / 2, 190, 176, WHITE, (accents or [accent] * n)[i])
        shots.append(frame.convert("RGB"))
    return shots


# --- Icons ---------------------------------------------------------------------------------------------------------

def icon(raw, sky_name, stars, moon_at, pose="idle", owl_height=760, visible=0.78, owl_x=512, land_height=620):
    size = 1024
    image = sky((size, size), sky_name, stars=stars, seed=11)
    if moon_at:
        moon(image, *moon_at)
    image.alpha_composite(land(size, land_height, sky_name, clearing=owl_x, front_gap=0.55), (0, size - land_height))
    peeking_owl(raw, pose, owl_height, image, owl_x, visible)
    return image.convert("RGB")


def rounded(image, size):
    image = image.resize((size, size), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4, size * 4), radius=size * 4 * 0.2237, fill=255)
    image.putalpha(mask.resize((size, size), Image.LANCZOS))
    return image


# --- The App Store page mock ---------------------------------------------------------------------------------------

def page(title, note, icon_image, shots, poster):
    width = 2200
    header_h = round(width * poster.height / poster.width)
    shot_w = (width - 120 - 3 * 36) // 4
    shot_h = round(shot_w * H / W)
    height = header_h + 320 + shot_h + 330
    board = Image.new("RGB", (width, height), (242, 242, 247))
    board.paste(poster.convert("RGB").resize((width, header_h), Image.LANCZOS), (0, 0))
    ic = rounded(icon_image, 230)
    board.paste(ic, (60, header_h - 115), ic)
    d = ImageDraw.Draw(board)
    d.text((320, header_h + 20), "Owlfolio: Stock Price Alerts", font=C.font(C.ROUNDED, 64, "Bold"), fill=(0, 0, 0))
    d.text((320, header_h + 102), "Buy the Dip, Track Your Stocks", font=C.font(C.ROUNDED, 44, "Medium"), fill=(110, 110, 115))
    y = header_h + 300
    for i, shot in enumerate(shots):
        tile = rounded_tile(shot.resize((shot_w, shot_h), Image.LANCZOS), 28)
        board.paste(tile, (60 + i * (shot_w + 36), y), tile)
    d.text((60, y + shot_h + 50), title, font=C.font(C.ROUNDED, 64, "Heavy"), fill=(0, 0, 0))
    import textwrap
    for k, line in enumerate(textwrap.wrap(note, 92)):
        d.text((60, y + shot_h + 140 + k * 54), line, font=C.font(C.ROUNDED, 40, "Medium"), fill=(90, 90, 95))
    return board


def rounded_tile(image, radius):
    image = image.convert("RGBA")
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *image.size), radius=radius, fill=255)
    image.putalpha(mask)
    return image


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    poster = Image.open(HD.HERE.parent / "AppStore/HeaderVideo/en/poster-day-night-3840x1646.png")
    night_stars = {"night": 70, "dusk": 25, "dawn": 15}
    concepts = {
        "A-moonlit-night": dict(
            title="A · Moonlit Night",
            note="The header's night: deep teal-navy sky, stars, one moon, the same firs running across every screenshot. Gold words, Dippy's eye color.",
            shots=strip(raw, ["night"] * 4, GOLD, night_stars, {0: (1080, 560, 70)}, "phone"),
            icon=icon(raw, "night", 40, (760, 250, 80))),
        "B-one-day": dict(
            title="B · One Day, One Night",
            note="The screenshots play the header's day as you swipe: teal day, dusk, night, dawn. Same forest throughout, words in each sky's own light.",
            shots=strip(raw, ["day", "dusk", "night", "dawn"], GOLD, night_stars, {2: (1060, 560, 70)}, "phone",
                        accents=[CREAM, CREAM, GOLD, CREAM]),
            icon=icon(raw, "day", 0, (780, 230, 74))),
        "C-dippy-peeks": dict(
            title="C · Dippy Peeks",
            note="The header's exact shot in every screenshot: Dippy rising from the bottom, eyes on the phone, firs around him. The icon is that same shot.",
            shots=strip(raw, ["night"] * 4, SEAFOAM, night_stars, {0: (1120, 470, 56)}, "peek"),
            icon=icon(raw, "night", 40, (790, 230, 66), pose="look-up", owl_height=900, visible=0.66)),
        "D-golden-dusk": dict(
            title="D · Golden Dusk",
            note="Everything at the header's warmest moment: violet sky, peach horizon, moon coming up. Calm, cozy and unlike any finance app.",
            shots=strip(raw, ["dusk"] * 4, CREAM, night_stars, {0: (1080, 620, 70)}, "phone"),
            icon=icon(raw, "dusk", 25, (760, 260, 80))),
    }
    for key, c in concepts.items():
        folder = out / key
        folder.mkdir(exist_ok=True)
        c["icon"].save(folder / "icon.png")
        for i, shot in enumerate(c["shots"], start=1):
            shot.save(folder / f"0{i}.png")
        page(c["title"], c["note"], c["icon"], c["shots"], poster).save(out / f"{key}.png")
        print("rendered", key)
    icons(raw, out, {k: v["icon"] for k, v in concepts.items()})


def icons(raw, out, made):
    """Every icon at App Store and Home Screen size, next to today's, on the header's poster."""
    current = Image.open(HD.HERE.parent.parent / "App/Assets.xcassets/AppIcon.appiconset/Icon.png").convert("RGB")
    items = [("Today", current)] + [(k.split("-", 1)[0], v) for k, v in made.items()]
    poster = Image.open(HD.HERE.parent / "AppStore/HeaderVideo/en/poster-day-night-3840x1646.png").convert("RGB")
    width, height = 2200, 900
    board = poster.resize((width, round(width * poster.height / poster.width)), Image.LANCZOS).crop((0, 0, width, height))
    board = Image.blend(board, Image.new("RGB", board.size, (0, 0, 0)), 0.35)
    d = ImageDraw.Draw(board)
    step = width // len(items)
    for i, (label, image) in enumerate(items):
        cx = step * i + step // 2
        big = rounded(image, 300)
        board.paste(big, (cx - 150, 120), big)
        small = rounded(image, 120)
        board.paste(small, (cx - 60, 500), small)
        d.text((cx, 690), label, font=C.font(C.ROUNDED, 56, "Bold"), fill=WHITE, anchor="ma")
    board.save(out / "icons.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
