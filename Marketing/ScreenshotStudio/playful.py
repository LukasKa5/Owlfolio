#!/usr/bin/env python3
"""Playful: the App Store set where Dippy is a friend. Ten images on one wide canvas in his forest at night, using
the seams between images as part of the story. Headlines centered and white with mint words, every screen whole and
readable; Dippy only ever covers sky, trees or a device's edge.

  1   "Hi, I'm Dippy." His waving portrait in a round badge on the corner of his Home screen.
  2|3 A giant Dippy rises from the trees across the seam, eyes on your buy zone.
  3   The real iOS notification is his speech bubble; 28 kinds of alerts, 10 free.
  4   He's thrilled about the odds, in his own bubble beside him.
  5   He leans out from behind the phone: you're beating the market.
  6   The flock's eyes shine out of the forest; the Fear & Greed card lifts out of the screen.
  7|8 He flies across the seam from a real-looking Home Screen to the iPad.
  9   He stands on your watch.
  10  Asleep under the moon.

Usage: python3 playful.py Raw ../AppStore/Concepts
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import concepts as K
import editorial as E

W, H = 1320, 2868
COUNT = 10
MINT = (47, 230, 160)
WHITE = (255, 255, 255)
NAVY = (11, 26, 46)
INK = (10, 27, 46)
FOREST = 1500


def outlined(canvas, shape, fill_layer):
    """Draws a shape with a soft shadow and a fine navy outline, then its fill, so white never melts into white."""
    ring_mask = shape.filter(ImageFilter.MaxFilter(13))
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 120), (0, 0), ring_mask)
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(18)), (0, 12))
    ring = Image.new("RGBA", canvas.size, NAVY + (255,))
    ring.putalpha(ring_mask)
    canvas.alpha_composite(ring)
    canvas.alpha_composite(fill_layer)


def speech(canvas, text, x, y, tip, max_width=560, size=56):
    """Dippy's speech bubble: white, rounded, a tail to his head. (x, y) is its top-left corner."""
    draw = ImageDraw.Draw(canvas)
    f = C.font(C.ROUNDED, size, "Heavy")
    lines = C.balanced(draw, text, f, max_width)
    w = round(max(draw.textlength(line, font=f) for line in lines) + 84)
    lh = round(size * 1.18)
    h = round(len(lines) * lh + 52)
    bx = min(max(tip[0], x + 70), x + w - 70)
    base_y = y + h if tip[1] > y + h else y
    shape = Image.new("L", canvas.size, 0)
    sd = ImageDraw.Draw(shape)
    sd.rounded_rectangle((x, y, x + w, y + h), radius=46, fill=255)
    sd.polygon([(bx - 38, base_y), (bx + 38, base_y), tip], fill=255)
    fill = Image.new("RGBA", canvas.size, WHITE + (255,))
    fill.putalpha(shape)
    outlined(canvas, shape, fill)
    for i, line in enumerate(lines):
        lw = draw.textlength(line, font=f)
        draw.text((x + (w - lw) / 2, y + 22 + i * lh), line, font=f, fill=INK)


def medallion(raw_dir, pose, diameter):
    """Dippy's portrait in a round badge: zoomed in on his face and waving wing, on the icon's navy, a white ring."""
    k = 3
    d = diameter * k
    owl = K.owl(raw_dir, pose, round(d * 0.86))
    inside = C.vertical_gradient((d, d), [(0, (34, 74, 110)), (1, (12, 30, 52))])
    # His face in the middle, the waving wing up in the corner, his body running out of the bottom of the badge.
    inside.alpha_composite(owl, (round(d * 0.4 - owl.width * 0.5), round(d * 0.16)))
    mask = Image.new("L", (d, d), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, d - 1, d - 1), fill=255)
    badge = Image.new("RGBA", (d, d), (0, 0, 0, 0))
    badge.paste(inside, (0, 0), mask)
    ImageDraw.Draw(badge).ellipse((5 * k, 5 * k, d - 5 * k, d - 5 * k), outline=WHITE, width=11 * k)
    return badge.resize((diameter, diameter), Image.LANCZOS)


def home_screen_with_apps(screen):
    """The widget Home Screen with a row of app icons and a dock, as silhouettes in soft colors, so it looks lived in."""
    screen = screen.convert("RGBA")
    layer = Image.new("RGBA", screen.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    colors = [((255, 120, 110), (236, 72, 76)), ((255, 205, 90), (245, 160, 30)), ((90, 220, 130), (40, 170, 90)),
              ((100, 170, 255), (30, 110, 235)), ((200, 140, 255), (150, 80, 230)), ((255, 140, 180), (230, 70, 120)),
              ((120, 220, 240), (40, 160, 210)), ((250, 250, 250), (215, 220, 230))]
    size, xs = 186, [117 + j * 300 for j in range(4)]

    def icon(x, y, pair, label=True):
        tile = C.vertical_gradient((size, size), [(0, pair[0]), (1, pair[1])])
        tile.putalpha(C.rounded_mask((size, size), 44))
        layer.alpha_composite(tile, (x, y))
        if label:
            d.rounded_rectangle((x + 38, y + size + 20, x + size - 38, y + size + 36), radius=8, fill=(255, 255, 255, 150))

    for j, x in enumerate(xs):
        icon(x, 790, colors[j])
    dock = Image.new("RGBA", (1240, 236), (255, 255, 255, 255))
    dock.putalpha(C.rounded_mask(dock.size, 96).point(lambda v: round(v * 0.22)))
    layer.alpha_composite(dock, (40, 2560))
    for j, x in enumerate(xs):
        icon(x, 2585, colors[4 + j], label=False)
    screen.alpha_composite(layer)
    return screen.convert("RGB")


def playful(raw_dir):
    get, raw = K.screens(raw_dir)
    story = C.ForestStory((W, H), COUNT, FOREST)
    canvas = story.canvas
    gx = lambda i, local: W * i + local
    owl = lambda pose, h: K.owl(raw_dir, pose, h)
    land = C.forest((W * COUNT, FOREST), -10 ** 9, moon=False, drop=0.1, sky=False)

    def put(layer, cx, cy, shadow=170):
        C.shadowed(canvas, layer, cx - layer.width / 2, cy - layer.height / 2, blur=80, offset=50, opacity=shadow)

    def headline(i, text, top=200, size=172):
        return story.title(i, text, top, size)

    def subline(i, text, y, size=60):
        ImageDraw.Draw(canvas).text((gx(i, W / 2), y), text, font=C.font(C.ROUNDED, size, "Semibold"), fill=WHITE, anchor="ma")

    def phone(screen, height, angle):
        plain = K.phone(screen, height)
        return plain, K.rotated(plain, angle)

    # --- Behind the trees: the giant Dippy rising across the seam between 2 and 3, his face clear of the trees.
    giant = owl("look-left", 1450)
    giant_top = 1040
    giant_center = (gx(2, 0), giant_top + giant.height / 2)
    C.paste_clipped(canvas, giant, round(giant_center[0] - giant.width / 2), giant_top)
    cut = round(giant_top + giant.height * 0.6)
    canvas.alpha_composite(land.crop((0, cut - (H - FOREST), land.width, FOREST)), (0, cut))

    # --- The flock's eyes in the forest of image 6, among the trees.
    for lx, y, size, look in [(110, 2330, 26, 0.6), (1215, 2240, 24, -0.6), (250, 2640, 34, 0.4), (1080, 2700, 30, -0.5),
                              (60, 2010, 18, 0.7), (1270, 1960, 18, -0.7), (640, 2790, 22, 0.0), (420, 2470, 20, 0.5)]:
        C.glowing_eyes(canvas, gx(5, lx), y, size, look=look)

    # 1 · Hi, I'm Dippy: his Home screen, his waving portrait in a round badge on its corner.
    end = headline(0, "Hi, I'm *Dippy.*", 210, 190)
    subline(0, "Your stock-watching owl.", end + 10, 70)
    plain, turned = phone(get("iphone-home"), 1700, -3)
    put(turned, gx(0, W / 2 - 30), 1930)
    badge = medallion(raw_dir, "wave", 480)
    C.shadowed(canvas, badge, gx(0, W - 500), 620, blur=40, offset=26, opacity=170)

    # 2 · Tell me what you'd pay: the phone on the left, the giant Dippy's eyes on it from the right.
    headline(1, "Tell me what\nyou'd *pay.*")
    plain, turned = phone(get("iphone-plan"), 1660, 4)
    put(turned, gx(1, 470), 1740)

    # 3 · It dipped: the notification is what Dippy says; what the alerts are, in one line.
    end = headline(2, "It dipped!\n*I'll tap you.*")
    subline(2, "28 kinds of alerts. 10 free, unlimited with Pro.", end + 20, 50)
    card = C.lock_alert_card(raw_dir, "en", width=1120)
    left, top = gx(2, 100), 960
    tip = (left + 40, top + card.height + 200)
    shape = Image.new("L", canvas.size, 0)
    sd = ImageDraw.Draw(shape)
    sd.rounded_rectangle((left, top, left + card.width, top + card.height), radius=round(card.height * 0.22), fill=255)
    sd.polygon([(left + 120, top + card.height - 4), (left + 260, top + card.height - 4), tip], fill=255)
    platter = card.getpixel((card.width // 2, card.height - 8))[:3]
    tail = Image.new("RGBA", canvas.size, platter + (255,))
    tail_mask = Image.new("L", canvas.size, 0)
    ImageDraw.Draw(tail_mask).polygon([(left + 120, top + card.height - 4), (left + 260, top + card.height - 4), tip], fill=255)
    tail.putalpha(tail_mask)
    outlined(canvas, shape, tail)
    canvas.alpha_composite(card, (left, top))

    # 4 · The odds: Dippy on the phone's corner, his words in a bubble beside him.
    headline(3, "See the odds\n*before you buy.*")
    plain, turned = phone(get("iphone-odds"), 1640, -4)
    center = (gx(3, W / 2 + 70), 1840)
    put(turned, *center)
    E.perch_on(canvas, raw_dir, "surprise", center, plain.size, -4, along=0.24, height=280)
    speech(canvas, "66% chance? I like it!", gx(3, 790), 600, (gx(3, 730), 830), max_width=380)

    # 5 · You vs the market: he leans out from behind the phone, his head on its right, blushing.
    headline(4, "Are you beating\nthe *market?*")
    peek = K.rotated(owl("blush", 740), -16)
    canvas.alpha_composite(peek, (round(gx(4, 950) - peek.width / 2), 1160))
    plain, turned = phone(get("iphone-matchup"), 1660, 4)
    put(turned, gx(4, 520), 1800)
    speech(canvas, "We are! +41.6 points.", gx(4, 640), 660, (gx(4, 1030), 1180), max_width=420)

    # 6 · The crowd: the phone with its Fear & Greed card lifted out of its own place.
    headline(5, "Is the crowd\n*scared or greedy?*", size=160)
    flock = get("iphone-flock")
    bezel = C.Bezel("iphone-18-pro-max")
    device, k = bezel.device(flock, 1620)
    left_b, top_b, right_b, _ = bezel.box
    sx = (right_b - left_b) / 1320 * k
    pad = 300
    layer = Image.new("RGBA", (device.width + pad * 2, device.height + pad * 2), (0, 0, 0, 0))
    layer.alpha_composite(device, (pad, pad))
    sentiment = raw("sentiment-card").convert("RGBA")
    box = (60, 1708, 1260, 1708 + round(sentiment.height * 1200 / sentiment.width))
    width = (box[2] - box[0]) * sx * 1.16
    lifted = sentiment.resize((round(width), round(sentiment.height * width / sentiment.width)), Image.LANCZOS)
    cx = pad + left_b * k + (box[0] + box[2]) / 2 * sx
    cy = pad + top_b * k + (box[1] + box[3]) / 2 * sx
    C.shadowed(layer, lifted, cx - lifted.width / 2, cy - lifted.height / 2, blur=44, offset=36, opacity=190)
    put(K.rotated(layer, -3), gx(5, W / 2), 1680)

    # 7 · A Home Screen that looks lived in, Dippy taking off toward the iPad.
    headline(6, "Always on your\n*Home Screen.*", size=168)
    plain, turned = phone(home_screen_with_apps(raw("iphone-home-widgets")), 1640, -4)
    put(turned, gx(6, 540), 1840)
    flyer = owl("wings", 480)
    canvas.alpha_composite(flyer, (round(gx(7, 0) - flyer.width / 2), 640))

    # 8 · iPad, where he's landing.
    headline(7, "Everything,\n*big on iPad.*")
    tablet, _ = C.Bezel("ipad-pro-13").device(C.fix_ipad_status(raw("ipad-home")), 1400)
    put(K.rotated(tablet, -4), gx(7, 700), 1920)

    # 9 · He stands on your watch.
    headline(8, "Right on\nyour *wrist.*")
    wrist, _ = C.Bezel("watch-series-11").device(C.watch_screen(raw("watch-today"), scroll=565), 1700)
    put(K.rotated(wrist, -5), gx(8, W / 2), 1900)
    E.perch_on(canvas, raw_dir, "look-down", (gx(8, W / 2), 1900), wrist.size, -5, along=0.5, height=330)

    # 10 · Asleep under the moon, the promises once.
    headline(9, "Sleep well.\n*I'm on watch.*", size=170)
    C.promises_stacked(canvas, gx(9, W / 2), 700, ["No login", "No ads", "Any broker"])
    C.full_moon(canvas, gx(9, W - 210), 1430, 96)
    sleeper = owl("sleep", 1300)
    top = H - round(sleeper.height * 0.74)
    C.paste_clipped(canvas, sleeper, round(gx(9, W / 2) - sleeper.width / 2), top)
    C.sleepy_zs(canvas, gx(9, W / 2 + 380), top - 140, unit=1.4)

    return story.frames([f"{i + 1:02d}" for i in range(COUNT)])


if __name__ == "__main__":
    K.save(playful(Path(sys.argv[1])), Path(sys.argv[2]) / "F-Playful-10")
    print("rendered Playful")
