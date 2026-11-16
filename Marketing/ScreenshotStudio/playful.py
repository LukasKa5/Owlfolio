#!/usr/bin/env python3
"""Playful: the App Store set where Dippy is a friend. Ten images on one wide canvas in his forest at night, using
the seams between images as part of the story. Headlines centered and white with mint words, every screen whole and
readable; Dippy only ever covers sky, trees or a device's edge.

  1   "Hi, I'm Dippy." His waving portrait in a round badge on the corner of his Home screen.
  2|3 Dippy peeks in from the right of image 2, watching your buy zone, a wing reaching into image 3.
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

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import compose as C
import concepts as K
import editorial as E

W, H = 1320, 2868
COUNT = 9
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


def speech(canvas, text, x, y, tip, max_width=440, size=60):
    """Dippy's speech bubble in the set's own style: the mint of the promise pills, the app's ink, the rounded heavy
    type of the headlines, a soft shadow, and a short tail to his head. (x, y) is its top-left corner."""
    draw = ImageDraw.Draw(canvas)
    f = C.font(C.ROUNDED, size, "Heavy")
    lines = text.split("\n") if "\n" in text else C.balanced(draw, text, f, max_width)
    w = round(max(draw.textlength(line, font=f) for line in lines) + 96)
    lh = round(size * 1.14)
    h = round(len(lines) * lh + 58)
    bx = min(max(tip[0], x + 80), x + w - 80)
    base_y = y + h if tip[1] > y + h else y
    shape = Image.new("L", canvas.size, 0)
    sd = ImageDraw.Draw(shape)
    sd.rounded_rectangle((x, y, x + w, y + h), radius=min(56, h // 2), fill=255)
    sd.polygon([(bx - 34, base_y - 2), (bx + 34, base_y - 2), tip], fill=255)
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 130), (0, 0), shape)
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(22)), (0, 16))
    fill = Image.new("RGBA", canvas.size, MINT + (255,))
    fill.putalpha(shape)
    canvas.alpha_composite(fill)
    for i, line in enumerate(lines):
        lw = draw.textlength(line, font=f)
        draw.text((x + (w - lw) / 2, y + 26 + i * lh), line, font=f, fill=INK)


def greeting(canvas, parts, x, y, tip, size=66):
    """A cleaner speech bubble for Dippy's hello: white, generously rounded, a soft lifted shadow, a curved tail,
    navy text with his name in the app's green; drawn at 4x so every edge is smooth. `parts` is [(text, color)]."""
    k = 4
    f = C.font(C.ROUNDED, size, "Heavy")
    measure = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    text_w = sum(measure.textlength(t, font=f) for t, _ in parts)
    w, h = round(text_w + size * 1.5), round(size * 2.05)
    pad = 120
    box_w, box_h = w + pad * 2, h + pad * 2 + 140
    shape = Image.new("L", (box_w * k, box_h * k), 0)
    d = ImageDraw.Draw(shape)
    d.rounded_rectangle((pad * k, pad * k, (pad + w) * k, (pad + h) * k), radius=h // 2 * k, fill=255)
    # The tail: a soft curve from the bubble's lower left down to Dippy.
    tx, ty = (tip[0] - x + pad), (tip[1] - y + pad)
    base_l, base_r = pad + h * 0.45, pad + h * 0.45 + size * 0.95
    pts = []
    for i in range(21):
        t = i / 20
        pts.append(((base_l + (tx - base_l) * t + 40 * t * (1 - t)) * k, ((pad + h - 4) + (ty - pad - h) * t) * k))
    for i in range(21):
        t = 1 - i / 20
        pts.append(((base_r + (tx - base_r) * t - 30 * t * (1 - t)) * k, ((pad + h - 4) + (ty - pad - h) * t) * k))
    d.polygon(pts, fill=255)
    shape = shape.resize((box_w, box_h), Image.LANCZOS)
    shadow = Image.new("RGBA", (box_w, box_h), (6, 16, 32, 0))
    shadow.putalpha(shape.point(lambda a: round(a * 0.42)))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(26)), (round(x - pad), round(y - pad + 20)))
    fill = Image.new("RGBA", (box_w, box_h), (255, 255, 255, 255))
    fill.putalpha(shape)
    canvas.alpha_composite(fill, (round(x - pad), round(y - pad)))
    draw = ImageDraw.Draw(canvas)
    tx0 = x + (w - text_w) / 2
    for t, color in parts:
        draw.text((tx0, y + h / 2), t, font=f, fill=color, anchor="lm")
        tx0 += draw.textlength(t, font=f)


def macbook(screen, width):
    """A MacBook seen from the front: the black lid with the screen, the notch, and the aluminium base."""
    k = width / 1200
    lid_w, lid_h = round(1100 * k), round(700 * k)
    border = round(22 * k)
    lid = Image.new("RGBA", (lid_w, lid_h), (0, 0, 0, 0))
    ImageDraw.Draw(lid).rounded_rectangle((0, 0, lid_w - 1, lid_h - 1), radius=round(40 * k), fill=(14, 15, 18, 255))
    inner = (lid_w - border * 2, lid_h - border * 2)
    shot = screen.convert("RGB").resize(inner, Image.LANCZOS).convert("RGBA")
    shot.putalpha(C.rounded_mask(inner, round(14 * k)))
    lid.alpha_composite(shot, (border, border))
    ImageDraw.Draw(lid).rounded_rectangle((lid_w / 2 - 60 * k, border - 2, lid_w / 2 + 60 * k, border + 18 * k), radius=round(8 * k), fill=(14, 15, 18, 255))
    base_h = round(40 * k)
    base = C.vertical_gradient((round(width), base_h), [(0, (214, 216, 222)), (0.5, (176, 178, 186)), (1, (120, 122, 130))])
    base.putalpha(C.rounded_mask(base.size, round(18 * k)))
    ImageDraw.Draw(base).rounded_rectangle((width / 2 - 110 * k, 0, width / 2 + 110 * k, 12 * k), radius=round(6 * k), fill=(150, 152, 160, 255))
    out = Image.new("RGBA", (round(width), lid_h + base_h - round(4 * k)), (0, 0, 0, 0))
    out.alpha_composite(lid, (round((width - lid_w) / 2), 0))
    out.alpha_composite(base, (0, lid_h - round(4 * k)))
    return out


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


def lifted_layer(screen, box, radius, height, scale, card=None):
    """A real phone with one card lifted straight out of its own place, larger, with a soft shadow and a fine rim.
    Returns the layer (unturned) and its padding."""
    bezel = C.Bezel("iphone-18-pro-max")
    device, k = bezel.device(screen, height)
    left, top, right, _ = bezel.box
    sx = (right - left) / 1320 * k
    pad = 320
    layer = Image.new("RGBA", (device.width + pad * 2, device.height + pad * 2), (0, 0, 0, 0))
    layer.alpha_composite(device, (pad, pad))
    x0, y0, x1, y1 = box
    width = (x1 - x0) * sx * scale
    if card is None:
        # Only the notification lifts out of its screen; every other screen stays flat and whole.
        lifted_layer.card_rect = (pad + left * k + x0 * sx, pad + top * k + y0 * sx, pad + left * k + x1 * sx, pad + top * k + y1 * sx)
        return layer, pad
    if False:
        crop = screen.convert("RGB").crop(box)
        card = crop.resize((round(width), round(crop.height * width / crop.width)), Image.LANCZOS).convert("RGBA")
        card.putalpha(C.rounded_mask(card.size, round(radius * width / (x1 - x0))))
    else:
        card = card.convert("RGBA").resize((round(width), round(card.height * width / card.width)), Image.LANCZOS)
    cx = pad + left * k + (x0 + x1) / 2 * sx
    cy = pad + top * k + (y0 + y1) / 2 * sx
    C.shadowed(layer, card, cx - card.width / 2, cy - card.height / 2, blur=46, offset=38, opacity=200)
    lifted_layer.card_rect = (cx - card.width / 2, cy - card.height / 2, cx + card.width / 2, cy + card.height / 2)
    rim = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle((1, 1, card.width - 2, card.height - 2), radius=round(radius * width / (x1 - x0)),
                                          outline=(255, 255, 255, 80), width=3)
    layer.alpha_composite(rim, (round(cx - card.width / 2), round(cy - card.height / 2)))
    return layer, pad


def magnified_dippy(raw_dir, screen, spot, owl_box, diameter, zoom):
    """A round magnifier for the Dippy sitting on the chart: the chart around him, larger, and him waving in it."""
    side = diameter / zoom
    crop = screen.convert("RGB").crop((round(spot[0] - side / 2), round(spot[1] - side / 2),
                                       round(spot[0] + side / 2), round(spot[1] + side / 2)))
    k = 3
    d = diameter * k
    view = crop.resize((d, d), Image.LANCZOS).convert("RGBA")
    # Paint over the sitting owl with the card's own navy, then put him back waving, a little larger.
    bx0, by0, bx1, by1 = owl_box
    scale = d / side
    cover = Image.new("L", view.size, 0)
    ImageDraw.Draw(cover).rounded_rectangle(((bx0 - spot[0] + side / 2) * scale - 22 * k, (by0 - spot[1] + side / 2) * scale - 18 * k,
                                             (bx1 - spot[0] + side / 2) * scale + 22 * k, (by1 - spot[1] + side / 2) * scale + 26 * k),
                                            radius=60 * k, fill=255)
    navy = view.getpixel((20 * k, d - 20 * k))
    view.paste(navy, (0, 0), cover.filter(ImageFilter.GaussianBlur(6 * k)))
    waving = K.owl(raw_dir, "wave", round((by1 - by0) * scale * 1.12))
    center_x = ((bx0 + bx1) / 2 - spot[0] + side / 2) * scale
    feet_y = (by1 - spot[1] + side / 2) * scale
    view.alpha_composite(waving, (round(center_x - waving.width / 2), round(feet_y - waving.height + 4 * k)))
    mask = Image.new("L", (d, d), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, d - 1, d - 1), fill=255)
    lens = Image.new("RGBA", (d, d), (0, 0, 0, 0))
    lens.paste(view, (0, 0), mask)
    ImageDraw.Draw(lens).ellipse((4 * k, 4 * k, d - 4 * k, d - 4 * k), outline=WHITE, width=10 * k)
    return lens.resize((diameter, diameter), Image.LANCZOS)


def watch_home(raw):
    """The watch app's own first screen, Dippy and his good morning on top, on the app's exact navy."""
    content = raw("watch-today").convert("RGB")
    px = content.load()
    first = next(y for y in range(content.height) if sum(px[content.width // 2, y]) > 30)
    content = content.crop((0, first, content.width, content.height))
    background = content.getpixel((4, 40))
    k = 4
    dw, dh = 416 * k, 496 * k
    display = Image.new("RGBA", (dw, dh), background + (255,))
    side, page_top = 14 * k, 104 * k
    page = content.resize((dw - side * 2, round(content.height * (dw - side * 2) / content.width)), Image.LANCZOS)
    page = page.crop((0, 0, page.width, dh - page_top)).convert("RGBA")
    display.alpha_composite(page, (side, page_top))
    draw = ImageDraw.Draw(display)
    clock = C.font(C.ROUNDED, 34 * k, "Semibold")
    name = C.font(C.ROUNDED, 38 * k, "Semibold")
    draw.text((dw - 40 * k - draw.textlength("9:41", font=clock), 18 * k), "9:41", font=clock, fill=WHITE)
    draw.text((dw - 40 * k - draw.textlength("Owlfolio", font=name), 56 * k), "Owlfolio", font=name, fill=MINT)
    return display


def realistic_home(raw):
    """A Home Screen laid out on iOS's own grid: the portfolio widget on top, two rows of apps, a small Dipwise widget
    beside two more apps, a last row, page dots and the dock, on the capture's own wallpaper."""
    source = raw("iphone-home-widgets").convert("RGB")
    # One wallpaper from top to bottom: the capture's own four corner colors blended smoothly, so the status bar and
    # the rest are the same sky with no band between them.
    corners = [source.getpixel(p) for p in ((24, 170), (1296, 170), (24, 2840), (1296, 2840))]
    small = Image.new("RGB", (2, 2))
    small.putdata(corners)
    screen = small.resize((source.width, source.height), Image.BILINEAR).convert("RGBA")
    # The status bar's clock and icons back on top, taken from the capture by their brightness and the green battery.
    bar = source.crop((0, 0, source.width, 150))
    r, g, b = bar.split()
    lum = bar.convert("L")
    bright = Image.eval(lum, lambda v: 255 if v > 175 else 0)
    # The battery's green: strong green, little red.
    battery = ImageChops.multiply(Image.eval(g, lambda v: 255 if v > 150 else 0), Image.eval(r, lambda v: 255 if v < 140 else 0))
    mask = ImageChops.lighter(bright, battery)
    mask = mask.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    glyphs = bar.convert("RGBA")
    glyphs.putalpha(mask)
    screen.alpha_composite(glyphs, (0, 0))
    xs = [117 + j * 300 for j in range(4)]
    size = 186
    label_font = C.font(C.TEXT, 34, "Medium")
    d = ImageDraw.Draw(screen)
    # Sixteen everyday apps and a dock of four, each its own color with a white SF Symbol, like a real iPhone.
    apps = [("Notes", "note-text", (255, 214, 92), (246, 178, 36)), ("Calendar", "calendar", (255, 112, 104), (232, 62, 70)),
            ("Photos", "photo-on-rectangle", (255, 160, 90), (238, 104, 64)), ("Camera", "camera-fill", (120, 128, 140), (72, 78, 90)),
            ("Mail", "envelope-fill", (90, 170, 255), (24, 112, 240)), ("Weather", "cloud-sun-fill", (100, 190, 255), (40, 120, 220)),
            ("Clock", "clock-fill", (70, 76, 88), (28, 32, 40)), ("Maps", "map-fill", (110, 214, 140), (46, 168, 96)),
            ("Books", "book-fill", (255, 170, 80), (240, 120, 30)), ("Podcasts", "mic-fill", (200, 120, 255), (140, 60, 220)),
            ("Fitness", "figure-run", (120, 230, 120), (40, 180, 70)), ("Wallet", "creditcard-fill", (60, 64, 76), (24, 26, 34)),
            ("Music", "music-note", (255, 110, 140), (240, 50, 90)), ("Phone", "phone-fill", (110, 220, 120), (40, 180, 70)),
            ("Safari", "safari-fill", (110, 190, 255), (30, 120, 240)), ("Messages", "message-fill", (110, 220, 120), (40, 180, 70))]
    dock_apps = [apps[13], apps[14], apps[15], apps[12]]
    grid = iter(apps)

    def icon(x, y, app=None, label=True):
        name, symbol, top, bottom = app or next(grid)
        tile = C.vertical_gradient((size, size), [(0, top), (1, bottom)])
        tile.putalpha(C.rounded_mask((size, size), 44))
        glyph = Image.open(Path(sys.argv[1]) / "AppSymbols" / f"app-{symbol}.png").convert("RGBA")
        glyph = glyph.crop(glyph.getbbox())
        k = 104 / max(glyph.size)
        glyph = glyph.resize((round(glyph.width * k), round(glyph.height * k)), Image.LANCZOS)
        white = Image.new("RGBA", glyph.size, (255, 255, 255, 255))
        white.putalpha(glyph.getchannel("A"))
        tile.alpha_composite(white, ((size - glyph.width) // 2, (size - glyph.height) // 2))
        screen.alpha_composite(tile, (x, y))
        if label:
            w = d.textlength(name, font=label_font)
            d.text((x + size / 2 - w / 2, y + size + 14), name, font=label_font, fill=(255, 255, 255, 235))

    def widget(box, at):
        crop = source.crop(box).convert("RGBA")
        crop.putalpha(C.rounded_mask(crop.size, 64))
        screen.alpha_composite(crop, at)
        w = d.textlength("Owlfolio", font=label_font)
        d.text((at[0] + crop.width / 2 - w / 2, at[1] + crop.height + 14), "Owlfolio", font=label_font, fill=(255, 255, 255, 235))

    widget((117, 219, 1203, 723), (117, 219))
    for x in xs:
        icon(x, 830)
    for x in xs:
        icon(x, 1130)
    widget((699, 1919, 1203, 2423), (117, 1430))
    icon(xs[2], 1430)
    icon(xs[3], 1430)
    icon(xs[2], 1730)
    icon(xs[3], 1730)
    for j, x in enumerate((618, 650, 682)):
        d.ellipse((x, 2420, x + 16, 2436), fill=(255, 255, 255, 230 if j == 0 else 110))
    dock = Image.new("RGBA", (1240, 236), (255, 255, 255, 255))
    dock.putalpha(C.rounded_mask(dock.size, 96).point(lambda v: round(v * 0.24)))
    screen.alpha_composite(dock, (40, 2560))
    for x, app in zip(xs, dock_apps):
        icon(x, 2585, app=app, label=False)
    return screen.convert("RGB")


def playful(raw_dir):
    get, raw = K.screens(raw_dir)
    # Several days and nights across the set, like the header: day, dusk, night, dawn, day, then night for the Flock's
    # glowing eyes, dawn, day, and night again for "Sleep well".
    # One real November day, as seen looking south: sunrise in the east (left), the low sun across the southern sky,
    # golden hour, the full moon rising in the east as the day ends (the Flock), then the moon climbing through the
    # night to "Sleep well". One body in each sky, always at least partly in view.
    # The sun steps evenly across the day, the same distance from image to image, on a low winter arc; then the full
    # moon does the same through the night. Each sits in the open sky between the headline and the phone.
    story = C.ForestStory((W, H), COUNT, FOREST, moments=[
        (0.38, "sun", 130, 1430), (0.08, "sun", 395, 960), (0.0, "sun", 660, 870), (0.06, "sun", 925, 960),
        (0.3, "sun", 1190, 1400), (0.55, "moon", 140, 1440, "sun", 1235, 1580), (0.82, "moon", 460, 960), (1.0, "moon", 860, 900),
        (1.0, "moon", 1190, 1000)])
    canvas = story.canvas
    gx = lambda i, local: W * i + local
    owl = lambda pose, h: K.owl(raw_dir, pose, h)
    land = C.forest((W * COUNT, FOREST), -10 ** 9, moon=False, drop=0.1, sky=False)

    def put(layer, cx, cy, shadow=170):
        C.shadowed(canvas, layer, cx - layer.width / 2, cy - layer.height / 2, blur=80, offset=50, opacity=shadow)

    def headline(i, text, top=200, size=172):
        return story.title(i, text, top, size)

    def subline(i, text, y, size=60):
        ImageDraw.Draw(canvas).text((gx(i, W / 2), y), text, font=C.font(C.ROUNDED, size, "Semibold"), fill=WHITE, anchor="ma",
                                    align="center", spacing=round(size * 0.22))

    def phone(screen, height, angle):
        plain = K.phone(screen, height)
        return plain, K.rotated(plain, angle)

    def lifted(i, screen, box, radius, scale, angle, center, height=1640, card=None):
        layer, pad = lifted_layer(screen, box, radius, height, scale, card=card)
        put(K.rotated(layer, angle), gx(i, center[0]), center[1])

    # --- The flock's eyes, only inside the trees of image 6: spots where the forest is solid all around.
    alpha = land.getchannel("A")
    import random
    rng = random.Random(3)
    spots = []
    for _ in range(4000):
        lx, y = rng.uniform(40, W - 40), rng.uniform(H - 1150, H - 140)
        ax, ay = round(W * 5 + lx), round(y - (H - FOREST))
        size = rng.choice([16, 18, 20, 22, 26])
        if not all(alpha.getpixel((min(alpha.width - 1, max(0, ax + dx)), min(alpha.height - 1, max(0, ay + dy)))) > 250
                   for dx in (-size * 3, 0, size * 3) for dy in (-size * 2, 0, size * 2)):
            continue
        # Clear of the phone in the middle, and apart from each other.
        if 230 < lx < 1090 and y < 2560:
            continue
        if any(abs(lx - sx_) < 170 and abs(y - sy_) < 140 for sx_, sy_, _ in spots):
            continue
        spots.append((lx, y, size))
        if len(spots) == 7:
            break
    for lx, y, size in spots:
        C.glowing_eyes(canvas, gx(5, lx), y, size, look=rng.uniform(-0.6, 0.6))

    # 1 · What the app does, in one line: never miss a dip. A magnifier right over the Dippy on his chart.
    end = headline(0, "Track stocks.\n*Never miss\na dip.*", 170, 184)
    home = get("iphone-home")
    bezel = C.Bezel("iphone-18-pro-max")
    device, k = bezel.device(home, 1700)
    left_b, top_b, right_b, _ = bezel.box
    sx = (right_b - left_b) / 1320 * k
    pad = 360
    layer = Image.new("RGBA", (device.width + pad * 2, device.height + pad * 2), (0, 0, 0, 0))
    layer.alpha_composite(device, (pad, pad))
    spot = (555, 1350)
    lens = magnified_dippy(raw_dir, home, spot, (481, 1277, 629, 1441), 540, 1.45)
    lx_ = pad + left_b * k + spot[0] * sx
    ly_ = pad + top_b * k + spot[1] * sx
    C.shadowed(layer, lens, lx_ - lens.width / 2, ly_ - lens.height / 2, blur=40, offset=30, opacity=190)
    put(K.rotated(layer, -3), gx(0, W / 2), 1850)
    # Dippy, magnified on his chart, says hello from just above the lens.
    owl_x = gx(0, W / 2) + lx_ - layer.width / 2
    owl_y = 1850 + ly_ - layer.height / 2
    greeting(canvas, [("Hi, I'm ", INK), ("Dippy!", (4, 108, 73))], owl_x + 222, owl_y - 375, (owl_x + 185, owl_y - 230), size=58)

    # 2 · Tell me where you'd buy: the buy zone lifted out of the phone; Dippy peeks in from the right, his eyes on
    # it, one wing running on into image 3.
    headline(1, "Tell me where\nyou'd *buy.*")
    lifted(1, get("iphone-plan"), (60, 1756, 1260, 2800), 72, 1.1, 3, (500, 1800))

    # 3 · It dipped: the lock screen, its alert lifted out toward you, Dippy sitting on top of it.
    end = headline(2, "It dipped!\nI'll *alert* you.")
    subline(2, "28 kinds of alerts", end + 20, 78)
    lock = raw("scene-lock").convert("RGB")
    alert_card = C.lock_alert_card(raw_dir, "en", width=1236)
    layer, pad = lifted_layer(lock, (42, 701, 1278, 938), 72, 1640, 1.16, card=alert_card)
    x0, y0, x1, _ = lifted_layer.card_rect
    sitter = owl("look-down", 220)
    layer.alpha_composite(sitter, (round(x1 - 70 - sitter.width / 2), round(y0 + 10 - sitter.height * 0.95)))
    put(K.rotated(layer, -3), gx(2, W / 2 + 120), 1900)

    # Dippy straddles the seam between 2 and 3, half of him in each, looking down at your buy zone.
    # The App Store shows a gap of about 66 pixels between screenshots. Dippy is drawn as one figure across images,
    # gap included, and the strip that falls in the gap is simply hidden, so on the store page he keeps his true
    # shape instead of looking stretched.
    gap = 66
    straddler = K.rotated(owl("look-left", 760), 22)
    seam = gx(2, 0)
    # Most of him in image 2, leaning in toward the buy zone; his back and tail run on into image 3.
    left = round(seam - straddler.width * 0.66)
    split = seam - left
    canvas.alpha_composite(straddler.crop((0, 0, split, straddler.height)), (left, 1120))
    canvas.alpha_composite(straddler.crop((split + gap, 0, straddler.width, straddler.height)), (seam, 1120))

    # 4 · The odds lifted out of the phone, closer to you; Dippy on the corner, his words beside him.
    headline(3, "See the odds\n*before you buy.*")
    center = (W / 2 + 70, 1840)
    lifted(3, get("iphone-odds"), (60, 383, 1260, 2226), 84, 1.08, -4, center)
    plain = K.phone(get("iphone-odds"), 1640)
    E.perch_on(canvas, raw_dir, "surprise", (gx(3, center[0]), center[1]), plain.size, -4, along=0.24, height=280)
    speech(canvas, "66% chance?\nI like it!", gx(3, 800), 620, (gx(3, 720), 790), max_width=420)

    # 5 · You vs the market lifted out; Dippy leans out from behind the phone, blushing.
    headline(4, "Are you beating\nthe *market?*")
    peek = K.rotated(owl("blush", 740), -16)
    canvas.alpha_composite(peek, (round(gx(4, 950) - peek.width / 2), 1160))
    lifted(4, get("iphone-matchup"), (60, 408, 1260, 1926), 84, 1.08, 4, (500, 1840))
    speech(canvas, "We are!\n+41.4 points.", gx(4, 780), 820, (gx(4, 1010), 1220), max_width=400)

    # 6 · The crowd: the investors card lifted out, large; the rest of the screen as it is.
    headline(5, "Is the crowd\n*scared or greedy?*", size=160)
    lifted(5, get("iphone-flock"), (60, 528, 1260, 1624), 84, 1.2, -3, (W / 2, 1700), height=1620)

    # 7 · The Home Screen, Dippy sitting on the phone's corner, looking on toward every device. App Store pages
    # put a gap between screenshots, so he stays whole inside this image.
    headline(6, "Always on your\n*Home Screen.*", size=168)
    plain, turned = phone(realistic_home(raw), 1640, -4)
    put(turned, gx(6, 560), 1880)
    E.perch_on(canvas, raw_dir, "look-right", (gx(6, 560), 1880), plain.size, -4, along=0.8, height=300)

    # 8 · Every device: the Mac at the back with Dippy winking on top, iPad, iPhone and watch in front.
    headline(7, "One owl,\n*every device.*")
    mac_screen = raw("mac-home").convert("RGB").crop((290, 0, 2360, 1344))
    laptop = macbook(mac_screen, 1180)
    mac_center = (gx(7, W / 2 + 30), 1470)
    put(laptop, *mac_center)
    lid_top = mac_center[1] - laptop.height / 2
    C.perch(canvas, raw_dir, "wink", gx(7, W / 2 + 400), lid_top + 6, 250)
    tablet, _ = C.Bezel("ipad-pro-13").device(C.fix_ipad_status(raw("ipad-home")), 900)
    put(K.rotated(tablet, 3), gx(7, 400), 2260)
    small_phone = K.phone(get("iphone-home"), 860)
    put(K.rotated(small_phone, -4), gx(7, 1010), 2270)
    watch_small, _ = C.Bezel("watch-series-11").device(watch_home(raw), 460)
    put(K.rotated(watch_small, -5), gx(7, 690), 2590)

    # 9 · Asleep under the moon, the promises once.
    headline(8, "Sleep well.\n*I'm on watch.*", size=170)
    C.promises_stacked(canvas, gx(8, W / 2), 700, ["No login", "No ads", "Any broker"])
    sleeper = owl("sleep", 1300)
    top = H - round(sleeper.height * 0.74)
    C.paste_clipped(canvas, sleeper, round(gx(8, W / 2) - sleeper.width / 2), top)
    C.sleepy_zs(canvas, gx(8, W / 2 + 380), top - 140, unit=1.4)

    return story.frames([f"{i + 1:02d}" for i in range(COUNT)])


if __name__ == "__main__":
    # The official iPhone set, in the three sizes App Store Connect takes.
    raw_dir, out = Path(sys.argv[1]), Path(sys.argv[2])
    shots = playful(raw_dir)
    C.save(shots, out / "iPhone-6.9")
    C.save(shots, out / "iPhone-6.5", size=(1284, 2778))
    C.save(shots, out / "iPhone-6.3", size=(1206, 2622))
    C.contact_sheet(shots, out / "preview-iphone.png", height=900)
