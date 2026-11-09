#!/usr/bin/env python3
"""Two full ten-image iPhone sets for Dipwise at 1320 × 2868, drawn on one wide canvas each so they read as one place:

Color Pop      The app's own colors (its mint, the header's teal, its amber, its red) across the top of each image,
               settling into the same navy night and Dippy's forest along the bottom of every image, unbroken from
               the first to the last. Each image lifts the one thing that matters straight out of its screen.
               iPhone, iPad, iPhone Duo and Apple Watch; it ends in the night, Dippy asleep.

Dippy's Day    The header video's day and night, as a set: the same teal day, the long warm dusk and the navy night,
               the same forest recolored the same way, the sun crossing the first images and the full moon rising
               over the last. From his 7:30 coffee to bedtime, Dippy shows what he does all day.

Usage: python3 story_sets.py Raw ../AppStore/Concepts
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import concepts as K
import header_daynight as HD

W, H = 1320, 2868
COUNT = 10
INK = (10, 27, 46)
WHITE = (255, 255, 255)
MINT = (47, 230, 160)
# The app's own colors (asset catalog, dark appearance) and the header video's day teal.
APP_MINT = (47, 230, 160)
TEAL = (32, 114, 144)
AMBER = (255, 178, 36)
RED = (255, 92, 99)
NAVY = (21, 46, 74)


def column_mask(values, height=H):
    """An L mask as wide as the canvas whose every column has the given 0–1 opacity."""
    strip = Image.new("L", (len(values), 1))
    strip.putdata([round(255 * max(0.0, min(1.0, v))) for v in values])
    return strip.resize((len(values), height), Image.NEAREST)


def curve(points, x):
    """Smoothly interpolated value at x from (x, value) pairs."""
    if x <= points[0][0]:
        return points[0][1]
    for (x0, v0), (x1, v1) in zip(points, points[1:]):
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0)
            return v0 + (v1 - v0) * t * t * (3 - 2 * t)
    return points[-1][1]


def chip(canvas, cx, top, text, light=True):
    d = ImageDraw.Draw(canvas)
    f = C.font(C.ROUNDED, 54, "Heavy")
    tw = d.textlength(text, font=f)
    w, h = round(tw + 96), 100
    pill = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pill.paste((255, 255, 255, 46) if light else (10, 27, 46, 46), (0, 0), C.rounded_mask(pill.size, h // 2))
    canvas.alpha_composite(pill, (round(cx - w / 2), top))
    d.text((cx - tw / 2, top + 17), text, font=f, fill=WHITE if light else INK)


def watch_device(raw, height):
    screen = C.watch_screen(raw("watch-today"), scroll=565)
    device, _ = C.Bezel("watch-series-11").device(screen, height)
    return device


def ipad_device(raw, height):
    device, _ = C.Bezel("ipad-pro-13").device(C.fix_ipad_status(raw("ipad-home")), height)
    return device


def duo_standing(raw, height):
    front, _ = C.Bezel("iphone-duo-outer-landscape", upside_down=True).device(raw("desk-mode"), height)
    return C.tent(front)


# MARK: - Color Pop

def color_pop(raw_dir):
    get, raw = K.screens(raw_dir)
    story = C.ForestStory((W, H), COUNT, 1500)
    canvas = story.canvas
    x = story.x
    colors = [APP_MINT, TEAL, AMBER, RED, NAVY, APP_MINT, TEAL, AMBER, RED, None]
    # Each image's color at the top, settling into the shared night above the trees. Neighbors blend at the seams.
    fade = Image.new("L", (1, H))
    for y in range(H):
        fade.putpixel((0, y), round(255 * (1 - C.smooth_share(min(1.0, max(0.0, (y - H * 0.34) / (H * 0.3)))))))
    for i, color in enumerate(colors):
        if color is None:
            continue
        layer = Image.new("RGBA", (W, H), color + (255,))
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse((-400, -900, W + 400, 1200), fill=(255, 255, 255, 44))
        layer.alpha_composite(glow.filter(ImageFilter.GaussianBlur(160)))
        layer.putalpha(fade.resize((W, H)))
        canvas.alpha_composite(layer, (W * i, 0))
    # The forest again on top of the color's lower edge, so the trees always stand in the same navy night.
    land = C.forest((W * COUNT, 1500), -10 ** 9, moon=False, drop=0.1, sky=False)
    canvas.alpha_composite(land, (0, H - 1500))

    def headline(i, text, dark_text):
        bg = colors[i]
        text_color = INK if dark_text else WHITE
        accent = WHITE if dark_text else (MINT if bg in (TEAL, NAVY, None) else INK)
        K.text_lines(canvas, text, x(i, W / 2), 200, 166, text_color, accent)

    def popped(i, screen, box, pose, tilt):
        layer, (cardx, cardy), pad = K.popped_phone(screen, box, 2320)
        dippy = K.owl(raw_dir, pose, 250)
        layer.alpha_composite(dippy, (round(cardx - 160 - dippy.width / 2), round(cardy - dippy.height * 0.9)))
        turned = K.rotated(layer, tilt)
        K.place(canvas, turned, x(i, W / 2 + (-40 if tilt < 0 else 40)), 760 - pad, blur=70, offset=50, opacity=120)

    lock = raw("scene-lock").convert("RGB")
    headline(0, "Buy the dip.\n*With a plan.*", True)
    popped(0, get("iphone-home"), (100, 1830, 1220, 2150), "wave", -5)
    headline(1, "Draw your\n*buy zone.*", False)
    popped(1, get("iphone-plan"), K.PLAN_ZONE, "look-down", 5)
    headline(2, "Know your\n*odds* first.", True)
    popped(2, get("iphone-odds"), (90, 1580, 1230, 1830), "surprise", -5)
    headline(3, "A tap the\nmoment it *dips.*", False)
    popped(3, lock, (42, 700, 1278, 950), "wings", 5)

    # 5 · The flock's mood: the card on its own, big, Dippy on top.
    headline(4, "Is the crowd\n*scared or greedy?*", False)
    card = K.rotated(K.piece(raw("sentiment-card"), None, 1120, radius=70), -3)
    K.place(canvas, card, x(4, W / 2), 1000, blur=70, offset=50, opacity=150)
    dippy = K.owl(raw_dir, "look-down", 330)
    canvas.alpha_composite(dippy, (round(x(4, W / 2 + 330) - dippy.width / 2), round(1000 - dippy.height * 0.8)))

    headline(5, "Are you beating\nthe *market?*", True)
    popped(5, get("iphone-matchup"), (60, 440, 1260, 1010), "blush", -5)

    # 7 · iPad, turned a little, running off the right edge into the next image.
    headline(6, "Everything,\n*big on iPad.*", False)
    tablet = K.rotated(C.yawed(ipad_device(raw, 1900), depth=0.08), 4)
    tablet_left = K.place(canvas, tablet, x(6, W / 2 + 170), 820, blur=80, offset=50, opacity=130)
    dippy = K.owl(raw_dir, "look-right", 250)
    canvas.alpha_composite(dippy, (round(tablet_left + 260 - dippy.width / 2), round(820 + 70 - dippy.height * 0.9)))

    # 8 · iPhone Duo standing in Desk Mode on the forest floor.
    headline(7, "*Desk Mode*\non iPhone Duo.", True)
    duo = duo_standing(raw, 760)
    C.standing_shadow(canvas, x(7, W / 2 - 40), 2240, duo.width * 0.9)
    K.place(canvas, duo, x(7, W / 2 - 40), 2240 - duo.height, blur=50, offset=30, opacity=110)
    dippy = K.owl(raw_dir, "look-left", 380)
    canvas.alpha_composite(dippy, (round(x(7, W - 170) - dippy.width / 2), round(2260 - dippy.height)))

    # 9 · Apple Watch, big.
    headline(8, "And on\nyour *wrist.*", False)
    wrist = watch_device(raw, 1900)
    K.place(canvas, wrist, x(8, W / 2), 760, blur=70, offset=50, opacity=140)

    # 10 · The night: Dippy asleep, the promises big.
    K.text_lines(canvas, "Sleep well.\n*I'm on watch.*", x(9, W / 2), 200, 166, WHITE, MINT)
    C.promises_stacked(canvas, x(9, W / 2), 690, ["No login", "No ads", "Any broker"])
    C.full_moon(canvas, x(9, W - 200), 1420, 84)
    sleeper = K.owl(raw_dir, "sleep", 1150)
    top = round(H - sleeper.height * 0.72)
    C.paste_clipped(canvas, sleeper, round(x(9, W / 2 - sleeper.width / 2)), top)
    C.sleepy_zs(canvas, x(9, W / 2 + 400), top - 110, unit=1.4)
    return story.frames([f"{i + 1:02d}" for i in range(COUNT)])


# MARK: - Dippy's Day

def dippys_day(raw_dir):
    get, raw = K.screens(raw_dir)
    total = W * COUNT
    # How dark it is across the set, in the header video's own steps: day, a long dusk, the navy night.
    darkness_at = [(0, 0.0), (W * 3.7, 0.0), (W * 4.6, 0.42), (W * 5.5, 0.6), (W * 6.6, 1.0), (total, 1.0)]
    dark = [curve(darkness_at, px) for px in range(total)]

    def mixed(layers):
        base = layers["day"].copy()
        dusk = layers["dusk"].copy()
        dusk.putalpha(Image.composite(dusk.getchannel("A"), Image.new("L", dusk.size, 0), column_mask([min(1, d * 2) for d in dark], dusk.height)))
        base.alpha_composite(dusk)
        night = layers["night"].copy()
        night.putalpha(Image.composite(night.getchannel("A"), Image.new("L", night.size, 0), column_mask([max(0, d * 2 - 1) for d in dark], night.height)))
        base.alpha_composite(night)
        return base

    lines = Image.new("RGBA", (total, H), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lines)
    for y in range(round(H * 0.06), H, 130):
        ld.line([(0, y), (total, y)], fill=(160, 210, 230, 16), width=2)
    skies = {}
    for name, stops in HD.SKIES.items():
        sky = C.vertical_gradient((total, H), stops)
        sky.alpha_composite(lines)
        skies[name] = sky
    canvas = mixed(skies)

    # Stars with the dark, as in the video.
    rng = random.Random(5)
    stars = Image.new("RGBA", (total, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(stars)
    for _ in range(COUNT * 46):
        sx, sy = rng.uniform(0, total), rng.uniform(H * 0.02, H * 0.52)
        level = max(0.0, min(1.0, (curve(darkness_at, sx) - 0.6) / 0.35))
        r = rng.choice([2.2, 3.0, 4.0])
        sd.ellipse((sx - r, sy - r, sx + r, sy + r), fill=(255, 255, 255, round(rng.randint(70, 180) * level)))
    canvas.alpha_composite(stars)

    # The sun crosses the first five images on one arc and sets behind the trees; the moon rises over the last four.
    def body(cx, cy, r, color, glow_color, reach):
        glow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse((cx - r * reach, cy - r * reach, cx + r * reach, cy + r * reach), fill=glow_color)
        canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(r * 1.2)))
        ImageDraw.Draw(canvas).ellipse((cx - r, cy - r, cx + r, cy + r), fill=color)

    # Rising warm over the trees in the first image, high and white at midday, low and orange at sunset.
    body(W * 0 + 1080, H * 0.47, 110, (255, 226, 170), (255, 220, 160, 130), 3.6)
    body(W * 2 + 1180, 980, 96, (255, 248, 226), (255, 244, 210, 120), 3.6)
    body(W * 4 + 1220, H * 0.47, 112, (255, 196, 128), (255, 180, 110, 150), 3.8)
    for mx, my in [(W * 8 + 1040, 1560)]:
        C.full_moon(canvas, mx, my, 92)

    # The forest, recolored for day, dusk and night exactly like the video, in front of the sun.
    night = C.forest((total, 1500), -10 ** 9, moon=False, drop=0.1, sky=False)
    full = lambda layer: (lambda c: (c.alpha_composite(layer, (0, H - 1500)), c)[1])(Image.new("RGBA", (total, H), (0, 0, 0, 0)))
    lands = {"night": full(night), "dusk": full(HD.recolor(night, (1.25, 1.0, 1.05), (22, 6, 16))),
             "day": full(HD.recolor(night, (1.3, 1.6, 1.3), (8, 26, 22)))}
    canvas.alpha_composite(mixed(lands))

    x = lambda i, local: W * i + local
    feet = H - 360

    def page(i, time, text):
        chip(canvas, x(i, W / 2), 170, time)
        K.text_lines(canvas, text, x(i, W / 2), 320, 158, WHITE, MINT)

    def holding(i, card, pose, card_top=820, owl_height=760, rings=False):
        if rings:
            ring = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
            rd = ImageDraw.Draw(ring)
            cx, cy = x(i, W / 2), card_top + card.height / 2
            for r, a in [(430, 50), (340, 90)]:
                rd.ellipse((cx - r * 1.7, cy - r, cx + r * 1.7, cy + r), outline=(255, 255, 255, a), width=8)
            canvas.alpha_composite(ring)
        K.place(canvas, card, x(i, W / 2), card_top, blur=60, offset=40, opacity=120)
        dippy = K.owl(raw_dir, pose, owl_height)
        canvas.alpha_composite(dippy, (round(x(i, W / 2) - dippy.width / 2), round(feet - dippy.height)))

    page(0, "7:30  Coffee", "Good morning.\nI'm *Dippy.*")
    holding(0, K.piece(get("iphone-home"), (55, 655, 1265, 1585), 940), "wave")
    page(1, "9:30  The market opens", "You pick\nthe *price.*")
    holding(1, K.piece(get("iphone-plan"), K.PLAN_ZONE, 980), "look-up", card_top=880)
    page(2, "11:00  Homework", "I do\nthe *math.*")
    holding(2, K.piece(raw("odds-card"), None, 620), "look-up", card_top=740, owl_height=620)
    page(3, "13:00  Lunch with the flock", "Scared or\n*greedy?*")
    holding(3, K.piece(raw("sentiment-card"), None, 980, radius=64), "look-up", card_top=900)
    page(4, "15:47  It dipped!", "*Buy zone!*\nTime to act.")
    holding(4, K.piece(raw("notification-card"), None, 1180, radius=64), "wings", card_top=960, rings=True)
    page(5, "17:30  Sunset", "Did we beat\nthe *market?*")
    holding(5, K.piece(get("iphone-matchup"), (60, 440, 1260, 1925), 900), "blush", card_top=820, owl_height=700)

    page(6, "19:00  Home", "I live on your\n*Home Screen.*")
    widgets = K.phone(C.fill_black_bottom(raw("iphone-home-widgets")), 1640)
    K.place(canvas, widgets, x(6, W / 2), 1000, blur=70, offset=40, opacity=150)
    dippy = K.owl(raw_dir, "look-down", 230)
    canvas.alpha_composite(dippy, (round(x(6, W / 2 + 220) - dippy.width / 2), round(1000 + 10 - dippy.height * 0.92)))

    page(7, "20:30  Desk", "*Desk Mode*\non iPhone Duo.")
    duo = duo_standing(raw, 740)
    C.standing_shadow(canvas, x(7, W / 2 - 40), feet, duo.width * 0.9)
    K.place(canvas, duo, x(7, W / 2 - 40), feet - duo.height, blur=50, offset=30, opacity=110)
    dippy = K.owl(raw_dir, "look-left", 440)
    canvas.alpha_composite(dippy, (round(x(7, W - 190) - dippy.width / 2), round(feet - dippy.height)))

    page(8, "22:00  On my rounds", "And on\nyour *wrist.*")
    wrist = watch_device(raw, 1600)
    K.place(canvas, wrist, x(8, W / 2), 860, blur=70, offset=50, opacity=150)

    page(9, "23:00  Bedtime", "Sleep well.\n*I'm on watch.*")
    C.promises_stacked(canvas, x(9, W / 2), 760, ["No login", "No ads", "Any broker"])
    sleeper = K.owl(raw_dir, "sleep", 1150)
    top = round(H - sleeper.height * 0.72)
    C.paste_clipped(canvas, sleeper, round(x(9, W / 2 - sleeper.width / 2)), top)
    C.sleepy_zs(canvas, x(9, W / 2 + 400), top - 110, unit=1.4)
    return [(f"{i + 1:02d}", canvas.crop((W * i, 0, W * (i + 1), H))) for i in range(COUNT)]


# MARK: - Night Pop: the icon's own night, cards lifted out exactly at their edges

# Exact outer edges of the cards, measured from the screens, and their corner radii at 3×.
HOME_HERO_CARD = (60, 528, 1260, 2204)
PLAN_ZONE_CARD = (60, 1549, 1260, 2761)
MATCHUP_CARD = (60, 408, 1260, 1926)
WIDGETS = {"portfolio": (117, 219, 1203, 723), "zones": (117, 1069, 1203, 1573),
           "stock": (117, 1919, 621, 2423), "zone": (699, 1919, 1203, 2423)}
HERO_RADIUS, CARD_RADIUS, WIDGET_RADIUS = 84, 72, 64


def exact(screen, box, radius, width):
    """A card cut out exactly at its own rounded edges, so nothing of what's around it comes along."""
    crop = screen.convert("RGB").crop(box)
    k = width / crop.width
    crop = crop.resize((round(width), round(crop.height * k)), Image.LANCZOS).convert("RGBA")
    crop.putalpha(C.rounded_mask(crop.size, round(radius * k)))
    return crop


def lifted_phone(screen, box, radius, height, scale=1.1):
    """A phone with one of its own cards lifted straight out of its place, larger, with a shadow and a fine rim."""
    bezel = C.Bezel("iphone-18-pro-max")
    device, k = bezel.device(screen, height)
    left, top, right, bottom = bezel.box
    sx = (right - left) / 1320 * k
    pad = 280
    layer = Image.new("RGBA", (device.width + pad * 2, device.height + pad * 2), (0, 0, 0, 0))
    layer.alpha_composite(device, (pad, pad))
    x0, y0, x1, y1 = box
    card = exact(screen, box, radius, (x1 - x0) * sx * scale)
    cx = pad + left * k + (x0 + x1) / 2 * sx
    cy = pad + top * k + (y0 + y1) / 2 * sx
    C.shadowed(layer, card, cx - card.width / 2, cy - card.height / 2, blur=44, offset=36, opacity=180)
    rim = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle((1, 1, card.width - 2, card.height - 2), radius=round(radius * sx * scale), outline=(255, 255, 255, 90), width=3)
    layer.alpha_composite(rim, (round(cx - card.width / 2), round(cy - card.height / 2)))
    return layer, (cx - card.width / 2, cy - card.height / 2, cx + card.width / 2), pad


def night_pop(raw_dir):
    """Ten images in the order a new user needs them: who Dippy is, what you tell him, what he does for you, the
    proof, then everywhere he lives, and the promise. Every phone is a real screen; every lifted card is cut at its
    own edge."""
    get, raw = K.screens(raw_dir)
    story = C.ForestStory((W, H), COUNT, 1500)
    canvas = story.canvas
    x = story.x
    rawobj = C.Raw(raw_dir)
    bezel = C.Bezel("iphone-18-pro-max")
    phone_top, phone_height = 780, 1990

    def title(i, text, top=170, size=166):
        story.title(i, text, top, size)

    def lifted(i, screen, box, radius, scale, perch_pose=None, card=None):
        """A real phone with one card lifted straight out of its own place."""
        layer, (cl, ct, cr), pad = lifted_phone(screen, box, radius, phone_height, scale=scale) if card is None else lifted_card_phone(screen, box, card, phone_height, scale)
        if perch_pose:
            dippy = K.owl(raw_dir, perch_pose, 250)
            layer.alpha_composite(dippy, (round(layer.width - pad - 210 - dippy.width / 2), round(pad + 8 - dippy.height * 0.95)))
        K.place(canvas, layer, x(i, W / 2), phone_top - pad, blur=70, offset=44, opacity=170)

    # 1 · Hi, I'm Dippy: the real Home screen, and a lens on Dippy where he sits on your chart.
    title(0, "Hi, I'm *Dippy.*", 170, 180)
    ImageDraw.Draw(canvas).text((x(0, W / 2), 400), "I watch your stocks, day and night.", font=C.font(C.ROUNDED, 70, "Semibold"), fill=(214, 228, 238), anchor="ma")
    home = get("iphone-home")
    device, k = bezel.device(home, 1880)
    left = K.place(canvas, device, x(0, W / 2 + 150), phone_top, blur=70, offset=44, opacity=170)
    sx = (bezel.box[2] - bezel.box[0]) / 1320 * k
    spot = (left + bezel.box[0] * k + 530 * sx, phone_top + bezel.box[1] * k + 1352 * sx)
    d = 540
    zoom = home.convert("RGB").crop((530 - 170, 1352 - 170, 530 + 170, 1352 + 170)).resize((d, d), Image.LANCZOS).convert("RGBA")
    circle = Image.new("L", (d * 4, d * 4), 0)
    ImageDraw.Draw(circle).ellipse((0, 0, d * 4 - 1, d * 4 - 1), fill=255)
    zoom.putalpha(circle.resize((d, d), Image.LANCZOS))
    # The lens beside the phone at Dippy's own height, a short leader line to where he sits.
    lens_c = (x(0, 300), spot[1] + 420)
    ring = 66
    link = ImageDraw.Draw(canvas)
    angle = math.atan2(lens_c[1] - spot[1], lens_c[0] - spot[0])
    start = (spot[0] + ring * math.cos(angle), spot[1] + ring * math.sin(angle))
    end = (lens_c[0] - (d / 2) * math.cos(angle), lens_c[1] - (d / 2) * math.sin(angle))
    link.line([start, end], fill=(255, 255, 255, 235), width=5)
    link.ellipse((spot[0] - ring, spot[1] - ring, spot[0] + ring, spot[1] + ring), outline=(255, 255, 255, 235), width=6)
    C.shadowed(canvas, zoom, lens_c[0] - d / 2, lens_c[1] - d / 2, blur=50, offset=34, opacity=190)
    ImageDraw.Draw(canvas).ellipse((lens_c[0] - d / 2 - 3, lens_c[1] - d / 2 - 3, lens_c[0] + d / 2 + 3, lens_c[1] + d / 2 + 3), outline=WHITE, width=10)

    # 2 · Tell me what you'd pay: the buy zone lifted out of the phone.
    title(1, "Tell me what\nyou'd *pay.*")
    lifted(1, get("iphone-plan"), PLAN_ZONE_CARD, CARD_RADIUS, 1.12, "look-down")

    # 3 · It dipped: the real lock screen, the notification lifted straight off it.
    title(2, "*It dipped!*\nI'll tap you.")
    lifted(2, raw("scene-lock").convert("RGB"), (42, 701, 1278, 938), 0, 1.16, "wings", card=True)

    # 4 · The odds, drawn into the night sky.
    title(3, "I'll show your\n*odds* first.")
    C.night_odds(story, 3, rawobj, raw_dir)

    # 5 · Are you beating the market: the answer lifted out.
    title(4, "Are you beating\nthe *market?*")
    lifted(4, get("iphone-matchup"), MATCHUP_CARD, HERO_RADIUS, 1.08, "blush")

    # 6 · The crowd's fear and greed.
    title(5, "Is the crowd\n*scared or greedy?*")
    C.night_gauge(story, 5, raw_dir)

    # 7 · The Home Screen: the real wallpaper and widgets as one floating screen, the portfolio widget lifted.
    title(6, "I live on your\n*Home Screen.*")
    widgets = raw("iphone-home-widgets").convert("RGB")
    panel_box = (0, 150, 1320, 2560)
    panel_w = 1060
    pk = panel_w / (panel_box[2] - panel_box[0])
    panel = widgets.crop(panel_box).resize((panel_w, round((panel_box[3] - panel_box[1]) * pk)), Image.LANCZOS).convert("RGBA")
    panel.putalpha(C.rounded_mask(panel.size, 110))
    panel_top = 700
    panel_left = K.place(canvas, panel, x(6, W / 2), panel_top, blur=70, offset=44, opacity=170)
    rim = Image.new("RGBA", panel.size, (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle((1, 1, panel.width - 2, panel.height - 2), radius=110, outline=(255, 255, 255, 70), width=3)
    canvas.alpha_composite(rim, (round(panel_left), panel_top))
    for name, scale in [("portfolio", 1.12)]:
        x0, y0, x1, y1 = WIDGETS[name]
        card = exact(widgets, WIDGETS[name], WIDGET_RADIUS, (x1 - x0) * pk * scale)
        cx = panel_left + (x0 + x1) / 2 * pk
        cy = panel_top + ((y0 + y1) / 2 - panel_box[1]) * pk
        C.shadowed(canvas, card, cx - card.width / 2, cy - card.height / 2, blur=44, offset=34, opacity=190)

    # 8 · iPad, Dippy sitting on its top edge.
    title(7, "Everything,\n*big on iPad.*")
    tablet = ipad_device(raw, 1700)
    K.place(canvas, tablet, x(7, W / 2), 900, blur=80, offset=50, opacity=150)
    C.perch(canvas, raw_dir, "look-down", x(7, W / 2 + tablet.width / 2 - 230), 900 + 14, 300)

    # 9 · Apple Watch, big.
    title(8, "And on\nyour *wrist.*")
    wrist = watch_device(raw, 1950)
    K.place(canvas, wrist, x(8, W / 2), 720, blur=70, offset=50, opacity=150)

    # 10 · Asleep under the moon, the promises big.
    title(9, "Sleep well.\n*I'm on watch.*")
    C.promises_stacked(canvas, x(9, W / 2), 690, ["No login", "No ads", "Any broker"])
    C.full_moon(canvas, x(9, W - 200), 1420, 84)
    sleeper = K.owl(raw_dir, "sleep", 1150)
    top = round(H - sleeper.height * 0.72)
    C.paste_clipped(canvas, sleeper, round(x(9, W / 2 - sleeper.width / 2)), top)
    C.sleepy_zs(canvas, x(9, W / 2 + 400), top - 110, unit=1.4)
    return story.frames([f"{i + 1:02d}" for i in range(COUNT)])


def lifted_card_phone(screen, box, _card, height, scale):
    """The lock screen with its first notification lifted off, drawn as iOS draws it, so its edges are clean."""
    bezel = C.Bezel("iphone-18-pro-max")
    device, k = bezel.device(screen, height)
    left, top, right, bottom = bezel.box
    sx = (right - left) / 1320 * k
    pad = 280
    layer = Image.new("RGBA", (device.width + pad * 2, device.height + pad * 2), (0, 0, 0, 0))
    layer.alpha_composite(device, (pad, pad))
    x0, y0, x1, y1 = box
    card = C.lock_alert_card(Path(sys.argv[1]), "en", width=round((x1 - x0) * sx * scale))
    cx = pad + left * k + (x0 + x1) / 2 * sx
    cy = pad + top * k + (y0 + y1) / 2 * sx
    C.shadowed(layer, card, cx - card.width / 2, cy - card.height / 2, blur=44, offset=36, opacity=190)
    return layer, (cx - card.width / 2, cy - card.height / 2, cx + card.width / 2), pad


def main(raw_dir, out_dir):
    if "--night" in sys.argv:
        K.save(night_pop(raw_dir), out_dir / "A3-Night-Pop-10")
        print("rendered Night Pop")
        return
    K.save(color_pop(raw_dir), out_dir / "A2-Color-Pop-10")
    print("rendered Color Pop")
    K.save(dippys_day(raw_dir), out_dir / "C2-Dippys-Day-10")
    print("rendered Dippy's Day")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
