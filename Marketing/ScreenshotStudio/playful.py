#!/usr/bin/env python3
"""Playful: the App Store set where Dippy is a friend, not a mascot. Ten images on one wide canvas in his forest at
night, using the seams between images as part of the story:

  1   Dippy peeks over the top of his phone to say hi.
  2|3 A giant Dippy rises from the trees across the seam, half in each image, eyes on your buy zone.
  3   The real iOS notification is his speech bubble: "It dipped!"
  4   He's thrilled about the odds.
  5   He peeks out from behind the phone: you're beating the market.
  6   A whole flock of owls looks up at what the crowd thinks.
  7|8 He flies across the seam from your Home Screen to the iPad.
  9   He stands on your watch.
  10  Asleep under the moon.

Every screen stays whole and readable; Dippy only ever covers sky, trees or a device's edge.

Usage: python3 playful.py Raw ../AppStore/Concepts
"""

import math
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
SOFT = (176, 196, 214)
FOREST = 1500


def playful(raw_dir):
    get, raw = K.screens(raw_dir)
    story = C.ForestStory((W, H), COUNT, FOREST)
    canvas = story.canvas
    gx = lambda i, local: W * i + local
    owl = lambda pose, h: K.owl(raw_dir, pose, h)
    land = C.forest((W * COUNT, FOREST), -10 ** 9, moon=False, drop=0.1, sky=False)

    def put(layer, cx, cy, shadow=170):
        C.shadowed(canvas, layer, cx - layer.width / 2, cy - layer.height / 2, blur=80, offset=50, opacity=shadow)

    def headline(i, text, top=200, size=176):
        # Drawn on the wide canvas, offset into the image.
        frame = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        end = E.title(frame, text, top, size)
        canvas.alpha_composite(frame, (W * i, 0))
        return end

    def phone(screen, height, angle):
        plain = K.phone(screen, height)
        return plain, K.rotated(plain, angle)

    # --- Behind the trees: the giant Dippy rising across the seam between 2 and 3.
    giant = owl("look-left", 1450)
    giant_top = 1040
    giant_center = (gx(2, 0), giant_top + giant.height / 2)
    C.paste_clipped(canvas, giant, round(giant_center[0] - giant.width / 2), giant_top)
    # The trees cover only his body, below the beak, so he rises out of the forest with his face clear.
    cut = round(giant_top + giant.height * 0.6)
    lower = land.crop((0, cut - (H - FOREST), land.width, FOREST))
    canvas.alpha_composite(lower, (0, cut))

    # 1 · Hi, I'm Dippy: he peeks over the top of his phone, his body behind it, his eyes just above the edge.
    end = headline(0, "Hi, I'm *Dippy.*", 210, 190)
    ImageDraw.Draw(canvas).text((gx(0, E.MARGIN), end + 30), "Your stock-watching friend.", font=C.font(C.ROUNDED, 68, "Semibold"), fill=SOFT)
    peeker = owl("wink", 1250)
    canvas.alpha_composite(peeker, (round(gx(0, W / 2) - peeker.width / 2), 640))
    plain, turned = phone(get("iphone-home"), 1640, -3)
    put(turned, gx(0, W / 2), 1180 + turned.height / 2)

    # 2 · Tell me what you'd pay: the phone on the left, the giant Dippy's eyes on it from the right.
    headline(1, "Tell me what\nyou'd *pay.*")
    plain, turned = phone(get("iphone-plan"), 1660, 4)
    put(turned, gx(1, 470), 1720)

    # 3 · It dipped: the notification is what Dippy says, its tail pointing at his beak.
    headline(2, "It dipped!\n*I'll tap you.*")
    ImageDraw.Draw(canvas).text((gx(2, E.MARGIN), 620), "That's me, on your lock screen.", font=C.font(C.ROUNDED, 62, "Semibold"), fill=SOFT)
    card = C.lock_alert_card(raw_dir, "en", width=1120)
    card_left, card_top = gx(2, 140), 930
    platter = card.getpixel((card.width // 2, card.height - 6))[:3]
    # A short comic tail toward him, stopping above his eyes.
    beak = (card_left + 40, card_top + card.height + 190)
    tail = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(tail).polygon([(card_left + 110, card_top + card.height - 4), (card_left + 250, card_top + card.height - 4), beak], fill=platter + (255,))
    C.shadowed(canvas, tail, 0, 0, blur=30, offset=18, opacity=110)
    C.shadowed(canvas, card, card_left, card_top, blur=36, offset=24, opacity=150)

    # 4 · The odds: Dippy on the phone's corner, thrilled.
    headline(3, "See the odds\n*before you buy.*")
    plain, turned = phone(get("iphone-odds"), 1640, -4)
    center = (gx(3, W / 2 + 40), 1760)
    put(turned, *center)
    E.perch_on(canvas, raw_dir, "surprise", center, plain.size, -4, along=0.26, height=300)
    C.bubble(canvas, "66% chance? I like it!", gx(3, 360), 860, unit=1.2, side="left", max_width=460, bounds=(gx(3, 60), gx(3, W - 60)))

    # 5 · You vs the market: Dippy peeks out from behind the phone, blushing.
    headline(4, "Are you beating\nthe *market?*")
    peek = owl("blush", 820)
    canvas.alpha_composite(peek, (round(gx(4, 1020) - peek.width / 2), 1180))
    plain, turned = phone(get("iphone-matchup"), 1660, 4)
    put(turned, gx(4, 560), 1760)
    C.bubble(canvas, "We are! +41.6 points.", gx(4, 1060), 1150, unit=1.2, side="right", max_width=420, bounds=(gx(4, 60), gx(4, W - 50)))

    # 6 · The flock: a crowd of owls looking up at what everyone thinks.
    headline(5, "Is the crowd\n*scared or greedy?*", size=160)
    plain, turned = phone(get("iphone-flock"), 1500, -3)
    put(turned, gx(5, W / 2), 1430)
    crowd = [("look-up", 300, 150), ("look-right", 250, 360), ("surprise", 260, 600), ("look-up", 340, 860), ("look-left", 260, 1150), ("blush", 230, 1250)]
    for pose, h, cx in sorted(crowd, key=lambda c: c[1]):
        member = owl(pose, h)
        canvas.alpha_composite(member, (round(gx(5, cx) - member.width / 2), round(H - 120 - member.height)))

    # 7 · Widgets, with Dippy taking off toward the iPad.
    headline(6, "Always on your\n*Home Screen.*", size=168)
    plain, turned = phone(C.fill_black_bottom(raw("iphone-home-widgets")), 1640, -4)
    put(turned, gx(6, 540), 1840)
    flyer = owl("wings", 480)
    canvas.alpha_composite(flyer, (round(gx(7, 0) - flyer.width / 2), 640))

    # 8 · iPad, where he's landing.
    headline(7, "Everything,\n*big on iPad.*")
    tablet, _ = C.Bezel("ipad-pro-13").device(C.fix_ipad_status(raw("ipad-home")), 1400)
    put(K.rotated(tablet, -4), gx(7, 720), 1900)

    # 9 · He stands on your watch.
    headline(8, "Right on\nyour *wrist.*")
    wrist, _ = C.Bezel("watch-series-11").device(C.watch_screen(raw("watch-today"), scroll=565), 1700)
    turned = K.rotated(wrist, -5)
    put(turned, gx(8, W / 2), 1900)
    E.perch_on(canvas, raw_dir, "look-down", (gx(8, W / 2), 1900), wrist.size, -5, along=0.5, height=330)

    # 10 · Asleep under the moon, the promises once.
    headline(9, "Sleep well.\n*I'm on watch.*", size=170)
    y = 700
    pill_font = C.font(C.ROUNDED, 76, "Heavy")
    d = ImageDraw.Draw(canvas)
    for label in ["No login", "No ads", "Any broker"]:
        w = d.textlength(label, font=pill_font) + 156
        pill = Image.new("RGBA", (round(w), 140), (0, 0, 0, 0))
        pill.paste(MINT, (0, 0), C.rounded_mask(pill.size, 70))
        pd = ImageDraw.Draw(pill)
        pd.ellipse((36, 39, 98, 101), fill=(10, 27, 46))
        pd.line([(52, 70), (63, 82), (82, 58)], fill=MINT, width=8, joint="curve")
        pd.text((120, 27), label, font=pill_font, fill=(10, 27, 46))
        C.shadowed(canvas, pill, gx(9, E.MARGIN), y, blur=24, offset=14, opacity=140)
        y += 170
    C.full_moon(canvas, gx(9, W - 250), 1000, 110)
    sleeper = owl("sleep", 1450)
    C.paste_clipped(canvas, sleeper, round(gx(9, W / 2 + 60) - sleeper.width / 2), H - round(sleeper.height * 0.74))
    C.sleepy_zs(canvas, gx(9, W - 380), H - sleeper.height * 0.74 - 150, unit=1.4)

    return story.frames([f"{i + 1:02d}" for i in range(COUNT)])


if __name__ == "__main__":
    K.save(playful(Path(sys.argv[1])), Path(sys.argv[2]) / "F-Playful-10")
    print("rendered Playful")
