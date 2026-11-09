#!/usr/bin/env python3
"""Editorial: a completely different App Store set for Dipwise. Ten images at 1320 × 2868 on the app icon's own navy.

Nothing centered and nothing symmetrical: left-aligned headlines set big, a small mint label above each, devices huge
and turned, running off the edges, fanned in pairs or seen in perspective, and Dippy enormous, peeking in from the side.
A soft mint glow drifts through the whole set, so the images belong together without a line or a forest.

Usage: python3 editorial.py Raw ../AppStore/Concepts
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import concepts as K

W, H = 1320, 2868
COUNT = 10
WHITE = (255, 255, 255)
MINT = (47, 230, 160)
SOFT = (176, 196, 214)
MARGIN = 96


def backdrop():
    """The icon's navy, top to bottom, with a mint glow that drifts from image to image and a few quiet stars."""
    total = W * COUNT
    canvas = C.vertical_gradient((total, H), [(0, (21, 46, 74)), (0.55, (11, 26, 46)), (1, (6, 13, 26))])
    glow = Image.new("RGBA", (total // 8, H // 8), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    # One glow per image, placed where that image's composition needs light, so they flow across the seams.
    spots = [(0.78, 0.72, 0.55), (0.30, 0.62, 0.5), (0.70, 0.35, 0.5), (0.35, 0.70, 0.5), (0.70, 0.62, 0.55),
             (0.30, 0.66, 0.5), (0.65, 0.58, 0.5), (0.40, 0.66, 0.55), (0.60, 0.60, 0.5), (0.70, 0.78, 0.6)]
    for i, (fx, fy, size) in enumerate(spots):
        cx, cy, r = (W * i + W * fx) / 8, H * fy / 8, W * size / 8
        gd.ellipse((cx - r, cy - r * 1.2, cx + r, cy + r * 1.2), fill=MINT + (46,))
    glow = glow.filter(ImageFilter.GaussianBlur(60)).resize((total, H), Image.BICUBIC)
    canvas.alpha_composite(glow)
    rng = random.Random(8)
    sd = ImageDraw.Draw(canvas)
    for _ in range(COUNT * 22):
        x, y = rng.uniform(0, total), rng.uniform(0, H)
        r = rng.choice([1.8, 2.4, 3.0])
        sd.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, rng.randint(40, 120)))
    return canvas


def eyebrow_and_title(frame, label, text, top, size=176, align="left"):
    """A small spaced mint label, then the headline set big, left-aligned, with *mint* words."""
    draw = ImageDraw.Draw(frame)
    label_font = C.font(C.TEXT, 46, "Bold")
    spaced = "  ".join(label.split(" "))
    spaced = " ".join(spaced)
    draw.text((MARGIN, top), spaced, font=label_font, fill=MINT)
    head = C.font(C.ROUNDED, size, "Heavy")
    widest = max(draw.textlength(line.replace("*", ""), font=head) for line in text.split("\n"))
    if widest > W - MARGIN * 2:
        size = size * (W - MARGIN * 2) / widest
        head = C.font(C.ROUNDED, size, "Heavy")
    y = top + 90
    for line in text.split("\n"):
        parts = line.split("*")
        x = MARGIN
        for i, part in enumerate(parts):
            draw.text((x, y), part, font=head, fill=MINT if i % 2 else WHITE)
            x += draw.textlength(part, font=head)
        y += round(size * 1.02)
    return y


def put(frame, layer, cx, cy, shadow=170):
    """Places a layer by its center, shadowed, clipped to this image only."""
    C.shadowed(frame, layer, cx - layer.width / 2, cy - layer.height / 2, blur=80, offset=50, opacity=shadow)


def device(screen, height, angle=0, yaw=None):
    layer = K.phone(screen, height)
    if yaw:
        layer = C.yawed(layer, depth=yaw, squeeze=0.9)
    return K.rotated(layer, angle) if angle else layer


def editorial(raw_dir):
    get, raw = K.screens(raw_dir)
    base = backdrop()
    frames = [base.crop((W * i, 0, W * (i + 1), H)) for i in range(COUNT)]
    owl = lambda pose, h: K.owl(raw_dir, pose, h)

    # 1 · Meet Dippy: he's enormous, leaning in from the right; your Home screen tilted on the left.
    f = frames[0]
    end = eyebrow_and_title(f, "MEET DIPPY", "Hi, I'm\n*Dippy.*", 190, size=210)
    ImageDraw.Draw(f).text((MARGIN, end + 20), "Your stock-watching owl.", font=C.font(C.ROUNDED, 66, "Semibold"), fill=SOFT)
    put(f, device(get("iphone-home"), 2000, angle=-9), 560, 1920)
    giant = owl("wave", 1350)
    C.paste_clipped(f, giant, round(W - giant.width * 0.66), H - giant.height + 60)

    # 2 · Buy zones: one huge phone, turned, running off the right and the bottom.
    f = frames[1]
    eyebrow_and_title(f, "BUY ZONES", "Tell me what\nyou'd *pay.*", 190)
    put(f, device(get("iphone-plan"), 2650, angle=-14), 860, 2050)

    # 3 · Alerts: the lock screen high and turned, the headline set low.
    f = frames[2]
    put(f, device(raw("scene-lock").convert("RGB"), 2050, angle=12), 720, 1080)
    eyebrow_and_title(f, "ALERTS", "It dipped!\n*I'll tap you.*", 2150)

    # 4 · Odds: two phones fanned, the odds in front.
    f = frames[3]
    eyebrow_and_title(f, "YOUR ODDS", "See the odds\n*before you buy.*", 190, size=160)
    put(f, device(get("iphone-plan"), 1850, angle=-12), 470, 1760, shadow=120)
    put(f, device(get("iphone-odds"), 1950, angle=8), 860, 1880)

    # 5 · You vs the market: the phone in deep perspective, as if it's lying back on a desk.
    f = frames[4]
    eyebrow_and_title(f, "YOU VS THE MARKET", "Are you\nbeating the\n*market?*", 190, size=176)
    put(f, device(get("iphone-matchup"), 2200, angle=-6, yaw=0.22), 780, 2090)

    # 6 · The flock: big and turned the other way, off the left edge.
    f = frames[5]
    eyebrow_and_title(f, "THE FLOCK", "Is the crowd\n*scared or greedy?*", 190, size=150)
    put(f, device(get("iphone-flock"), 2500, angle=13), 560, 2050)

    # 7 · Widgets: the Home Screen standing tall, cut by the bottom edge.
    f = frames[6]
    eyebrow_and_title(f, "WIDGETS", "Always on your\n*Home Screen.*", 190, size=164)
    put(f, device(C.fill_black_bottom(raw("iphone-home-widgets")), 2700, angle=-5), 700, 2350)

    # 8 · iPad: huge and turned, Dippy sitting on its top edge.
    f = frames[7]
    eyebrow_and_title(f, "IPAD", "Everything,\n*big on iPad.*", 190, size=176)
    tablet = K.rotated(C.Bezel("ipad-pro-13").device(C.fix_ipad_status(raw("ipad-home")), 2100)[0], -8)
    put(f, tablet, 800, 1850)
    sitter = owl("look-down", 270)
    f.alpha_composite(sitter, (round(1000 - sitter.width / 2), round(985 - sitter.height * 0.92)))

    # 9 · Apple Watch, enormous, turned, the band running off the bottom.
    f = frames[8]
    eyebrow_and_title(f, "APPLE WATCH", "Right on\nyour *wrist.*", 190)
    wrist, _ = C.Bezel("watch-series-11").device(C.watch_screen(raw("watch-today"), scroll=565), 2500)
    put(f, K.rotated(wrist, -12), 760, 1900)

    # 10 · The promise: big type, the promises, and Dippy asleep, enormous, from the corner.
    f = frames[9]
    eyebrow_and_title(f, "NO LOGIN · NO ADS · ANY BROKER", "Sleep well.\n*I'm on watch.*", 190, size=170)
    bottom = 760
    pill_font = C.font(C.ROUNDED, 74, "Heavy")
    d = ImageDraw.Draw(f)
    for label in ["No login", "No ads", "Any broker"]:
        w = d.textlength(label, font=pill_font) + 150
        pill = Image.new("RGBA", (round(w), 136), (0, 0, 0, 0))
        pill.paste(MINT, (0, 0), C.rounded_mask(pill.size, 68))
        pd = ImageDraw.Draw(pill)
        pd.ellipse((34, 38, 94, 98), fill=(10, 27, 46))
        pd.line([(50, 68), (60, 79), (79, 56)], fill=MINT, width=8, joint="curve")
        pd.text((116, 26), label, font=pill_font, fill=(10, 27, 46))
        C.shadowed(f, pill, MARGIN, bottom, blur=24, offset=14, opacity=140)
        bottom += 166
    C.full_moon(f, W - 230, 900, 110)
    sleeper = owl("sleep", 1900)
    C.paste_clipped(f, sleeper, round(W - sleeper.width * 0.8), H - round(sleeper.height * 0.7))
    C.sleepy_zs(f, W - 260, H - sleeper.height * 0.7 - 120, unit=1.6)

    return [(f"{i + 1:02d}", frame) for i, frame in enumerate(frames)]


if __name__ == "__main__":
    K.save(editorial(Path(sys.argv[1])), Path(sys.argv[2]) / "E-Editorial-10")
    print("rendered Editorial")
