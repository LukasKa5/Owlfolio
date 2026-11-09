#!/usr/bin/env python3
"""Four alternative App Store directions for Dipwise, each a five-image iPhone set at 1320 × 2868, drawn from the
same real app screens as the current set so they can be compared side by side.

A · Color Pop      Apple's own product marketing: one bold color per image, a tilted phone running off the bottom,
                   and the one card that matters lifted out of it, big. Dippy peeks from behind the card.
B · Big Numbers    Editorial, like Flighty and Apple Newsroom: warm paper white, one giant number per image that
                   carries the whole idea, the phone rising from the bottom edge underneath it.
C · Dippy's Day    Character-led, like Duolingo and Gentler Streak: one day in Dippy's life from sunrise to midnight
                   across the set. No phones; Dippy holds the app's real cards, big.
D · Carousel       One continuous ribbon of screens gliding through the set: each image frames one screen in a phone,
                   the next screen already sliding in across the edge, so swiping feels like scrolling the app.

Usage: python3 concepts.py Raw ../AppStore/Concepts
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C

W, H = 1320, 2868
INK = (10, 27, 46)
WHITE = (255, 255, 255)
MINT = (47, 230, 160)
DEEP_GREEN = (18, 128, 88)

# Boxes of the parts that matter, in raw screen coordinates (1320 × 2868).
HOME_HERO = (55, 520, 1265, 1720)
PLAN_ZONE = (60, 1560, 1260, 2330)
MATCHUP_HERO = (60, 400, 1260, 1925)


def screens(raw_dir):
    raw = C.Raw(raw_dir)
    get = lambda name: C.fix_iphone_clock(raw(name)) if name in ("iphone-home", "iphone-matchup") else raw(name).convert("RGB")
    return get, raw


def phone(screen, height):
    device, _ = C.Bezel("iphone-18-pro-max").device(screen, height)
    return device


def piece(image, box, width, radius=58):
    """A real part of a screen, cut out with rounded corners at the given width."""
    crop = image.convert("RGB").crop(box) if box else image.convert("RGBA")
    crop = crop.resize((round(width), round(crop.height * width / crop.width)), Image.LANCZOS).convert("RGBA")
    mask = C.rounded_mask(crop.size, radius)
    crop.putalpha(Image.composite(crop.split()[3], Image.new("L", crop.size, 0), mask))
    return crop


def rotated(layer, degrees):
    return layer.rotate(degrees, resample=Image.BICUBIC, expand=True)


def place(canvas, layer, cx, top, blur=60, offset=40, opacity=150):
    x = cx - layer.width / 2
    C.shadowed(canvas, layer, x, top, blur=blur, offset=offset, opacity=opacity)
    return x


def text_lines(canvas, text, cx, top, size, color, accent, weight="Heavy", path=C.ROUNDED, max_width=W * 0.88, gap=1.04):
    """Centered lines with *accent* words; shrinks to fit. Returns the bottom edge."""
    draw = ImageDraw.Draw(canvas)
    f = C.font(path, size, weight)
    widest = max(draw.textlength(line.replace("*", ""), font=f) for line in text.split("\n"))
    if widest > max_width:
        size = size * max_width / widest
        f = C.font(path, size, weight)
    y = top
    for line in text.split("\n"):
        parts = line.split("*")
        x = cx - sum(draw.textlength(p, font=f) for p in parts) / 2
        for i, part in enumerate(parts):
            draw.text((x, y), part, font=f, fill=accent if i % 2 else color)
            x += draw.textlength(part, font=f)
        y += round(size * gap)
    return y


def owl(raw_dir, pose, height):
    return C.owl_image(raw_dir, pose, height)


def save(frames, folder):
    folder.mkdir(parents=True, exist_ok=True)
    for name, image in frames:
        image.convert("RGB").save(folder / f"{name}.png", optimize=True)
    w = 420
    h = round(H * w / W)
    strip = Image.new("RGB", (w * len(frames) + 16 * (len(frames) - 1), h), (30, 30, 30))
    for i, (_, image) in enumerate(frames):
        strip.paste(image.convert("RGB").resize((w, h), Image.LANCZOS), (i * (w + 16), 0))
    strip.save(folder.parent / f"preview-{folder.name}.png", optimize=True)


# MARK: - A · Color Pop

def popped_phone(screen, box, height, scale=1.18):
    """A phone with one part of its own screen lifted straight out of its place, larger and casting a shadow, so
    the card reads as the screen coming toward you, not a copy of it. Returns the layer and the card's top-right."""
    bezel = C.Bezel("iphone-18-pro-max")
    device, k = bezel.device(screen, height)
    left, top, right, bottom = bezel.box
    sx = (right - left) / 1320 * k
    pad = 260
    layer = Image.new("RGBA", (device.width + pad * 2, device.height + pad * 2), (0, 0, 0, 0))
    layer.alpha_composite(device, (pad, pad))
    x0, y0, x1, y1 = box
    region_w = (x1 - x0) * sx
    card = piece(screen, box, region_w * scale, radius=round(52 * scale * sx * 2))
    cx = pad + left * k + (x0 + x1) / 2 * sx
    cy = pad + top * k + (y0 + y1) / 2 * sx
    C.shadowed(layer, card, cx - card.width / 2, cy - card.height / 2, blur=40, offset=34, opacity=170)
    rim = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle((1, 1, card.width - 2, card.height - 2), radius=round(52 * scale * sx * 2), outline=(255, 255, 255, 140), width=3)
    layer.alpha_composite(rim, (round(cx - card.width / 2), round(cy - card.height / 2)))
    return layer, (cx + card.width / 2, cy - card.height / 2), pad

def color_pop(raw_dir):
    get, raw = screens(raw_dir)
    lock = raw("scene-lock").convert("RGB")
    pages = [
        ((47, 230, 160), INK, WHITE, "Buy the dip.\n*With a plan.*", get("iphone-home"), (100, 1830, 1220, 2150), "wave", -5),
        ((12, 30, 54), WHITE, MINT, "Draw your\n*buy zone.*", get("iphone-plan"), PLAN_ZONE, "look-down", 5),
        ((255, 196, 72), INK, WHITE, "Know your\n*odds* first.", get("iphone-odds"), (90, 1580, 1230, 1830), "surprise", -5),
        ((255, 104, 96), WHITE, INK, "A tap the\nmoment it *dips.*", lock, (42, 700, 1278, 950), "wings", 5),
        ((122, 94, 255), WHITE, (255, 226, 120), "Are you beating\nthe *market?*", get("iphone-matchup"), (60, 440, 1260, 1010), "blush", -5),
    ]
    frames = []
    for i, (bg, color, accent, headline, screen, box, pose, tilt) in enumerate(pages):
        canvas = Image.new("RGBA", (W, H), bg + (255,))
        # A soft light from the top, so the color feels like a lit studio wall, not a flat fill.
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse((-400, -900, W + 400, 1300), fill=(255, 255, 255, 46))
        canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(160)))
        text_lines(canvas, headline, W / 2, 210, 168, color, accent)
        layer, (cardx, cardy), pad = popped_phone(screen, box, 2380)
        # Dippy sits on the lifted card's top corner, then the whole phone tilts together.
        dippy = owl(raw_dir, pose, 260)
        corner_x = cardx - 160 if tilt > 0 else cardx - (cardx - pad) * 0 - 160
        layer.alpha_composite(dippy, (round(corner_x - dippy.width / 2), round(cardy - dippy.height * 0.9)))
        turned = rotated(layer, tilt)
        place(canvas, turned, W / 2 + (-40 if tilt < 0 else 40), 760 - pad, blur=70, offset=50, opacity=110)
        frames.append((f"0{i + 1}", canvas))
    return frames


# MARK: - B · Big Numbers

def big_numbers(raw_dir):
    get, raw = screens(raw_dir)
    paper = (247, 244, 238)
    pages = [
        ("DIPPY WATCHES", "24/7", "your stocks, while you live your life.", get("iphone-home")),
        ("YOUR BUY ZONE", "$206", "the price you'd happily pay. Set it once.", get("iphone-plan")),
        ("CHANCE TO GET THERE", "66%", "within 30 days. Odds before you buy.", get("iphone-odds")),
        ("WHEN IT DIPS", "9:41", "a tap on your lock screen. Not a minute late.", raw("scene-lock").convert("RGB")),
        ("AHEAD OF THE S&P 500", "+41.6", "points over five years. See if you are.", get("iphone-matchup")),
    ]
    frames = []
    for i, (label, number, caption, screen) in enumerate(pages):
        canvas = Image.new("RGBA", (W, H), paper + (255,))
        draw = ImageDraw.Draw(canvas)
        label_font = C.font(C.TEXT, 50, "Bold")
        spaced = " ".join(label)
        lw = draw.textlength(spaced, font=label_font)
        draw.text(((W - lw) / 2, 210), spaced, font=label_font, fill=DEEP_GREEN)
        number_font = C.font(C.ROUNDED, 470, "Heavy")
        nw = draw.textlength(number, font=number_font)
        if nw > W * 0.92:
            number_font = C.font(C.ROUNDED, 470 * W * 0.92 / nw, "Heavy")
            nw = draw.textlength(number, font=number_font)
        draw.text(((W - nw) / 2, 250), number, font=number_font, fill=INK)
        text_lines(canvas, caption, W / 2, 800, 66, (92, 100, 112), INK, weight="Semibold", path=C.TEXT, max_width=W * 0.82)
        device = phone(screen, 2250)
        place(canvas, device, W / 2, 1090, blur=80, offset=40, opacity=70)
        if i == 0:
            dippy = owl(raw_dir, "wink", 190)
            canvas.alpha_composite(dippy, (round(W / 2 + device.width / 2 - 230), round(1090 + 8 - dippy.height * 0.9)))
        frames.append((f"0{i + 1}", canvas))
    return frames


# MARK: - C · Dippy's Day

def lerp(a, b, t):
    return tuple(round(a[k] + (b[k] - a[k]) * t) for k in range(3))


def dippys_day(raw_dir):
    get, raw = screens(raw_dir)
    count = 5
    # Sky colors at the top and the horizon for each image, morning to midnight; blended across the edges.
    tops = [(255, 183, 148), (122, 190, 255), (72, 160, 236), (255, 128, 112), (12, 26, 48)]
    horizons = [(255, 226, 190), (205, 234, 255), (186, 226, 250), (255, 196, 140), (26, 52, 86)]
    canvas = Image.new("RGBA", (W * count, H))
    column = Image.new("RGB", (W * count, H))
    for x in range(0, W * count, 4):
        t = x / W - 0.5
        i = max(0, min(count - 2, math.floor(t)))
        k = max(0.0, min(1.0, t - i))
        k = k * k * (3 - 2 * k)
        top, bottom = lerp(tops[i], tops[i + 1], k), lerp(horizons[i], horizons[i + 1], k)
        strip = C.gradient((4, H), top, bottom)
        column.paste(strip, (x, 0))
    canvas.paste(column, (0, 0))
    # The sun just rising over the first hill.
    sun = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(sun).ellipse((W * 0 + 900, H - 760, W * 0 + 1220, H - 440), fill=(255, 236, 170, 255))
    canvas.alpha_composite(sun.filter(ImageFilter.GaussianBlur(5)))
    halo = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(halo).ellipse((W * 0 + 760, H - 900, W * 0 + 1360, H - 300), fill=(255, 236, 170, 70))
    canvas.alpha_composite(halo.filter(ImageFilter.GaussianBlur(80)))
    # Rolling hills along the bottom of the whole day, a little darker each hour.
    hills = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    hd = ImageDraw.Draw(hills)
    points = [(x, H - 520 + 70 * math.sin(x / 520) + 40 * math.sin(x / 190)) for x in range(0, W * count + 20, 20)]
    hd.polygon(points + [(W * count, H), (0, H)], fill=(255, 255, 255, 255))
    shade = Image.new("RGBA", canvas.size)
    for x in range(0, W * count, 4):
        t = max(0.0, min(1.0, (x / W - 0.5) / (count - 1)))
        shade.paste(lerp((116, 190, 140), (16, 40, 52), t ** 1.4) + (255,), (x, 0, x + 4, H))
    canvas.paste(shade, (0, 0), hills)
    # Stars and a moon for the last hours.
    night = ImageDraw.Draw(canvas)
    import random
    rng = random.Random(4)
    for _ in range(90):
        x, y = rng.uniform(W * 3.6, W * 5), rng.uniform(0, H * 0.55)
        a = round(200 * max(0.0, min(1.0, (x / W - 3.6) / 0.8)))
        r = rng.choice([2.5, 3.5, 4.5])
        night.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, a))
    C.full_moon(canvas, W * 4 + 1130, 1560, 80)

    def chip(index, text, dark):
        d = ImageDraw.Draw(canvas)
        f = C.font(C.ROUNDED, 56, "Heavy")
        tw = d.textlength(text, font=f)
        w, h = tw + 96, 104
        x = W * index + (W - w) / 2
        pill = Image.new("RGBA", (round(w), h), (0, 0, 0, 0))
        pill.paste((255, 255, 255, 70) if dark else (10, 27, 46, 40), (0, 0), C.rounded_mask(pill.size, h // 2))
        canvas.alpha_composite(pill, (round(x), 170))
        d.text((x + 48, 186), text, font=f, fill=WHITE if dark else INK)

    pages = [
        ("7:30  Coffee", "Good morning.\nI'm *Dippy.*", False, piece(get("iphone-home"), (55, 655, 1265, 1585), 940), "wave", 1500),
        ("11:00  Planning", "You pick\nthe *price.*", False, piece(get("iphone-plan"), PLAN_ZONE, 980), "look-up", 1560),
        ("14:20  Homework", "I do\nthe *math.*", False, piece(raw("odds-card"), None, 680), "look-up", 1600),
        ("15:47  It dipped!", "*Buy zone!*\nTime to act.", True, piece(raw("notification-card"), None, 1180, radius=64), "wings", 1560),
        ("23:00  Bedtime", "Sleep well.\n*I'm on watch.*", True, None, "sleep", 1500),
    ]
    for i, (time, headline, dark, card, pose, owl_height) in enumerate(pages):
        chip(i, time, dark)
        accent = (255, 236, 150) if i == 3 else (MINT if dark else DEEP_GREEN)
        text_lines(canvas, headline, W * i + W / 2, 330, 160, WHITE if dark else INK, accent)
        dippy = owl(raw_dir, pose, owl_height if pose != "sleep" else 1250)
        feet = H - 430
        if card is not None:
            card_top = 820 if i != 3 else 900
            place(canvas, card, W * i + W / 2, card_top, blur=60, offset=40, opacity=110)
            if i == 3:
                # The alert, ringing.
                ring = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
                rd = ImageDraw.Draw(ring)
                cx, cy = W * i + W / 2, card_top + card.height / 2
                for r, a in [(420, 50), (330, 90)]:
                    rd.ellipse((cx - r * 1.8, cy - r, cx + r * 1.8, cy + r), outline=(255, 255, 255, a), width=8)
                canvas.alpha_composite(ring)
                place(canvas, card, W * i + W / 2, card_top, blur=60, offset=40, opacity=110)
            small = owl(raw_dir, pose, 760)
            canvas.alpha_composite(small, (round(W * i + W / 2 - small.width / 2), round(feet - small.height)))
        else:
            C.promises_stacked(canvas, W * i + W / 2, 720, ["No login", "No ads", "Any broker"], unit=0.9)
            canvas.alpha_composite(dippy, (round(W * i + W / 2 - dippy.width / 2), round(H - dippy.height * 0.78)))
            C.sleepy_zs(canvas, W * i + W / 2 + 380, H - dippy.height * 0.78 - 80, unit=1.3)
    return [(f"0{i + 1}", canvas.crop((W * i, 0, W * (i + 1), H))) for i in range(count)]


# MARK: - D · Carousel

def carousel(raw_dir):
    get, raw = screens(raw_dir)
    count = 5
    canvas = C.plain_sky((W, H), count)
    main = [get("iphone-home"), get("iphone-plan"), get("iphone-odds"), raw("scene-lock").convert("RGB"), get("iphone-matchup")]
    between = [get("iphone-flock"), raw("iphone-home-widgets").convert("RGB"), raw("iphone-plan-smart").convert("RGB"), get("iphone-flock")]
    titles = ["Meet *Dippy.*\nHe watches your stocks.", "Show me where\nyou'd *buy.*", "See your *odds*\nbefore you buy.",
              "Get a tap the\n*moment it dips.*", "Are you beating\nthe *market?*"]
    # The ribbon: a soft lane of light the screens glide along.
    lane = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(lane).rounded_rectangle((0, 1260, W * count, 2560), radius=640, fill=(47, 230, 160, 26))
    canvas.alpha_composite(lane.filter(ImageFilter.GaussianBlur(120)))
    # Screens between the images, half in each, smaller and set back, as if the ribbon keeps scrolling.
    for k, screen in enumerate(between, start=1):
        card = piece(screen, None, 640, radius=70).filter(ImageFilter.GaussianBlur(2.5))
        dim = Image.new("RGBA", card.size, (8, 18, 34, 150))
        dim.putalpha(Image.composite(Image.new("L", card.size, 150), Image.new("L", card.size, 0), card.split()[3]))
        card.alpha_composite(dim)
        place(canvas, card, W * k, 1180, blur=50, offset=30, opacity=120)
    for i, screen in enumerate(main):
        C.title(canvas, W * i, W, titles[i], 190, 150)
        device = phone(screen, 2000)
        place(canvas, device, W * i + W / 2, 760, blur=70, offset=40, opacity=170)
    # Little arrows of travel on the lane, pointing on to the next image.
    d = ImageDraw.Draw(canvas)
    for k in range(1, count):
        x, y = W * k, 2700
        for j in (-60, 0, 60):
            d.line([(x + j - 18, y - 22), (x + j + 6, y), (x + j - 18, y + 22)], fill=(47, 230, 160, 255 - abs(j) * 2), width=9, joint="curve")
    perch_pose = ["wave", "look-down", "surprise", "wings", "blush"]
    for i, pose in enumerate(perch_pose):
        dippy = owl(raw_dir, pose, 230)
        canvas.alpha_composite(dippy, (round(W * i + W / 2 + 270 - dippy.width / 2), round(760 + 10 - dippy.height * 0.92)))
    return [(f"0{i + 1}", canvas.crop((W * i, 0, W * (i + 1), H))) for i in range(count)]


def main(raw_dir, out_dir):
    for name, make in [("A-Color-Pop", color_pop), ("B-Big-Numbers", big_numbers), ("C-Dippys-Day", dippys_day), ("D-Carousel", carousel)]:
        save(make(raw_dir), out_dir / name)
        print("rendered", name)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
