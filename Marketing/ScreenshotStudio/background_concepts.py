"""Background concepts for the App Store set, none of them the forest: twelve worlds built from the icon (Dippy's
white feathers and their little chevrons, his amber eyes, navy ink, orange beak) and from the header video's
sun-driven sky. The same images 1 to 6 (headlines, phones, cards, Dippy, pills) are drawn over each, so only the world
changes. Every sun obeys sky.py: orange only around a low sun.

Run:  python3 Marketing/ScreenshotStudio/background_concepts.py Marketing/ScreenshotStudio/Raw Marketing [names...]
Writes Marketing/Concepts/Backgrounds/<name>/01-06.png, a strip per concept, and overview.png.
"""

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import compose as C

Image.MAX_IMAGE_PIXELS = None
import sky as S
import store_final as F

W, H, N = F.W, F.H, 9
TW = W * N
NAVY = (10, 27, 46)
AMBER = (255, 178, 36)
AMBER_DEEP = (240, 130, 20)
MINT = (47, 230, 160)
GREEN = (6, 125, 85)


def to_image(rgb):
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def gradient(stops, width=TW, height=H):
    return np.repeat(S.column(height, stops)[:, None, :], width, axis=1)


def grid(width=TW, height=H):
    ys, xs = np.mgrid[0:height, 0:width].astype(np.float32)
    return xs, ys


def stars(canvas, count, top=0.0, bottom=0.55, seed=7, level=1.0, width=None):
    width = width or canvas.width
    rng = random.Random(seed)
    d = ImageDraw.Draw(canvas)
    for _ in range(count):
        x, y = rng.uniform(0, width), rng.uniform(H * top, H * bottom)
        r = rng.choice([2.2, 3.0, 4.2])
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, round(rng.randint(70, 190) * level)))


def blur_layer(canvas, draw, radius):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    draw(ImageDraw.Draw(layer))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(radius)))


def eye(canvas, cx, cy, r, look=(0.0, 0.0), lid=0.0):
    """One of Dippy's eyes as the icon draws it: a navy ring, the amber iris, the navy pupil, a white glint, with a
    soft amber glow around it. `lid` closes it from the top (0 open, 1 shut)."""
    size = round(r * 4)
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    m = size / 2
    g = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse((m - r * 1.5, m - r * 1.5, m + r * 1.5, m + r * 1.5), fill=AMBER + (80,))
    layer.alpha_composite(g.filter(ImageFilter.GaussianBlur(r * 0.4)))
    body = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(body)
    d.ellipse((m - r, m - r, m + r, m + r), fill=(18, 30, 48, 255))
    ir = r * 0.8
    px, py = m + look[0] * r * 0.12, m + look[1] * r * 0.12
    d.ellipse((px - ir, py - ir, px + ir, py + ir), fill=AMBER + (255,))
    pr = ir * 0.52
    d.ellipse((px - pr, py - pr, px + pr, py + pr), fill=(10, 20, 34, 255))
    gr = pr * 0.38
    d.ellipse((px - pr * 0.45 - gr, py - pr * 0.5 - gr, px - pr * 0.45 + gr, py - pr * 0.5 + gr), fill=(255, 255, 255, 255))
    if lid > 0:
        cut = Image.new("L", layer.size, 255)
        ImageDraw.Draw(cut).rectangle((0, 0, size, m - r + lid * 2 * r), fill=0)
        body.putalpha(Image.fromarray(np.minimum(np.asarray(body.getchannel("A")), np.asarray(cut))))
    layer.alpha_composite(body)
    canvas.alpha_composite(layer, (round(cx - m), round(cy - m)))


# --- 1 · Iris -------------------------------------------------------------------------------------------------

def iris():
    """Dippy's eye, up close: each image sits on a huge amber iris rising from the bottom, with fine radial fibres and
    a navy pupil that looks toward the next image, so swiping feels like his gaze moving with you. Navy ink above,
    for the headlines."""
    xs, ys = grid(W, H)
    canvas = Image.new("RGBA", (TW, H))
    for i in range(N):
        rgb = gradient([(0, (8, 22, 40)), (1, (12, 30, 52))], width=W)
        cx, cy, R = W / 2, H + 260, 1500
        dx, dy = xs - cx, ys - cy
        r = np.sqrt(dx ** 2 + dy ** 2) / R
        a = np.arctan2(dy, dx)
        fibres = 0.5 + 0.5 * np.sin(a * 90 + np.sin(a * 13) * 2)
        k = np.clip(r, 0, 1)[..., None]
        amber = (np.array(AMBER, np.float32) * (1 - 0.35 * k) + np.array(AMBER_DEEP, np.float32) * 0.35 * k) * (0.94 + 0.06 * fibres[..., None])
        inside = np.clip((1 - r) * 40, 0, 1)[..., None]
        rim = np.exp(-((r - 1) / 0.025) ** 2)[..., None]
        look = (i - 4) / 4 * 0.22
        pupil_c = (cx + look * R, cy - 0.05 * R)
        pr = np.sqrt((xs - pupil_c[0]) ** 2 + (ys - pupil_c[1]) ** 2) / (R * 0.42)
        pupil = np.clip((1 - pr) * 60, 0, 1)[..., None]
        rgb = rgb * (1 - inside) + amber * inside
        rgb = rgb * (1 - rim * 0.85) + np.array((6, 14, 26), np.float32) * rim * 0.85
        rgb = rgb * (1 - pupil) + np.array((8, 16, 30), np.float32) * pupil
        tile = to_image(rgb)
        gx, gy = pupil_c[0] - R * 0.2, pupil_c[1] - R * 0.24
        blur_layer(tile, lambda d: d.ellipse((gx - 110, gy - 110, gx + 110, gy + 110), fill=(255, 255, 255, 235)), 5)
        stars(tile, 16, 0, 0.3, seed=4 + i, level=0.5)
        canvas.paste(tile, (W * i, 0))
    return canvas


# --- 2 · Feather Light (light) --------------------------------------------------------------------------------

def feather_light():
    """Light and quiet, like Apple's own pages: Dippy's white plumage as soft embossed chevrons (the little v's on his
    chest in the icon), large and calm, fading up into a clean white top for navy headlines, with one warm amber
    light, his eye color, glowing low behind the devices."""
    rgb = gradient([(0, (252, 253, 254)), (0.5, (243, 247, 251)), (1, (226, 234, 243))])
    xs, ys = grid()
    warm = np.exp(-(((xs - W * 4.5) / (W * 3.2)) ** 2 + ((ys - H * 0.95) / (H * 0.45)) ** 2))[..., None]
    rgb = rgb * (1 - warm * 0.18) + np.array((255, 214, 150), np.float32) * warm * 0.18
    canvas = to_image(rgb)
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    shade = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d, sd = ImageDraw.Draw(layer), ImageDraw.Draw(shade)
    size, step = 150, 290
    for row in range(8):
        y = H - 1450 + row * 220
        fade = min(1, (row + 1) / 3)
        for x in range(-step, TW + step, step):
            x += (row % 2) * step / 2
            pts = [(x - size, y - size * 0.55), (x, y), (x + size, y - size * 0.55)]
            sd.line([(p[0] + 6, p[1] + 16) for p in pts], fill=(120, 145, 175, round(150 * fade)), width=38, joint="curve")
            d.line(pts, fill=(255, 255, 255, round(255 * fade)), width=38, joint="curve")
            d.line([(p[0], p[1] - 6) for p in pts], fill=(228, 236, 245, round(255 * fade)), width=8, joint="curve")
    canvas.alpha_composite(shade.filter(ImageFilter.GaussianBlur(10)))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(1)))
    return canvas


# --- 3 · A Day in a Swipe -------------------------------------------------------------------------------------

def day_in_a_swipe():
    """No land at all, only sky, like Apple's Weather. The sky.py day runs image by image from sunrise to deep night,
    each image's colors set by where its sun is: dawn's amber, a clear teal noon, golden hour, sunset's orange, rose
    dusk with the full moon rising, then night and stars. A thin navy horizon grounds every image."""
    horizon = H - 380
    days = [(0.04, 0.12), (0.45, 0.25), (0.8, 0.5), (0.5, 0.8), (0.2, 0.9), (0.02, 0.92), (-0.25, None), (-0.55, None), (-0.7, None)]
    canvas = Image.new("RGBA", (TW, H))
    for i, (alt, sx) in enumerate(days):
        sun_x = W * (sx if sx is not None else 1.4)
        tile = to_image(S.paint(W, H, alt, sun_x, horizon, reach=max(W, H * 0.6)))
        dark = S.darkness(alt)
        if dark > 0.55:
            stars(tile, 90, 0, 0.8, seed=30 + i, level=min(1, (dark - 0.55) / 0.35))
        if sx is not None:
            y = horizon - alt * (horizon - H * 0.25) / 0.8
            C.sun_disc(tile, sun_x, y, 85, alt)
        if i >= 5:
            mx = W * (0.12 if i == 5 else 0.3 + 0.2 * (i - 6))
            my = horizon - (0.08 + 0.3 * (i - 5)) * (horizon - H * 0.25)
            C._light(tile, mx, my, 68, "moon")
        ground = to_image(gradient([(0, (14, 26, 44)), (1, (6, 14, 26))], width=W, height=H - horizon))
        mask = Image.new("L", (W, H - horizon), 0)
        ImageDraw.Draw(mask).polygon([(0, 30)] + [(x, 20 + 14 * math.sin((x + W * i) / 420)) for x in range(0, W + 40, 40)] + [(W, H), (0, H)], fill=255)
        ground.putalpha(mask)
        tile.alpha_composite(ground, (0, horizon))
        canvas.paste(tile, (W * i, 0))
    return canvas


# --- 4 · Night Watch ------------------------------------------------------------------------------------------

def night_watch():
    """Deep navy night and, low in every image, Dippy's two big amber eyes glowing out of the dark, the way an owl
    watches at night. They look around from image to image and blink once: the app's promise as a picture, someone
    watching your stocks while you sleep."""
    canvas = to_image(gradient([(0, (6, 14, 28)), (0.6, (12, 28, 50)), (1, (4, 10, 20))]))
    stars(canvas, 500, 0, 0.7, seed=12)
    looks = [(-1, -0.6), (0, -1), (1, -0.4), (0.6, -1), (-0.8, -1), (0, -0.2), (1, -1), (-1, -0.8), (0, -1)]
    for i, look in enumerate(looks):
        cx, cy, r = W * i + W / 2, H - 170, 250
        lid = 0.55 if i == 4 else 0.0
        eye(canvas, cx - 300, cy, r, look=look, lid=lid)
        eye(canvas, cx + 300, cy, r, look=look, lid=lid)
        C.aa_shapes(canvas, lambda d, k, cx=cx, cy=cy: d.polygon([((cx - 46) * k, (cy + 70) * k), ((cx + 46) * k, (cy + 70) * k), (cx * k, (cy + 150) * k)], fill=255), (250, 150, 40))
    return canvas


# --- 5 · Orbit ------------------------------------------------------------------------------------------------

def orbit():
    """A calm navy sky drawn like a watch face: fine concentric arcs sweep across the whole set, and the sun and the
    full moon travel along them, the sun warm and low in the first images, the moon high in the last, with a few mint
    points (your alerts) waiting on the rings."""
    rgb = gradient([(0, (8, 20, 38)), (1, (14, 34, 58))])
    xs, ys = grid()
    R0, gap = 6500, 140
    cx, cy = TW / 2, H * 0.55 + R0
    dist = np.sqrt((xs - cx) ** 2 + (ys - cy) ** 2)
    rings = np.zeros_like(dist)
    for k in range(16):
        rad = R0 + k * gap
        rings = np.maximum(rings, np.exp(-((dist - rad) / 2.6) ** 2) * (0.38 if k % 4 == 0 else 0.16))
    canvas = to_image(rgb + rings[..., None] * 255)
    stars(canvas, 260, 0, 0.5, seed=5, level=0.7)

    def on_ring(k, x):
        rad = R0 + k * gap
        return x, cy - math.sqrt(max(0, rad ** 2 - (x - cx) ** 2))

    C.sun_disc(canvas, *on_ring(12, W * 1.2), 120, 0.08)
    C._light(canvas, *on_ring(10, W * 7.8), 90, "moon")
    rng = random.Random(3)
    d = ImageDraw.Draw(canvas)
    for _ in range(16):
        k = rng.choice([0, 2, 4, 6, 8, 12, 14])
        x, y = on_ring(k, rng.uniform(0, TW))
        if not 0 < y < H:
            continue
        d.ellipse((x - 14, y - 14, x + 14, y + 14), fill=MINT + (255,))
        d.ellipse((x - 34, y - 34, x + 34, y + 34), outline=MINT + (90,), width=4)
    return canvas


# --- 6 · The Dip ----------------------------------------------------------------------------------------------

def the_dip():
    """The app's whole idea as one landscape across the set: the horizon is a price line, high on the first images,
    falling into one deep dip in the middle where a mint buy zone glows, and climbing out again. The sun sets right
    into the dip (sky.py's sunset), and the ground below is the chart's own filled area, fading to navy."""
    base = H - 900
    dip_x = W * 4.5
    xs = np.arange(TW, dtype=np.float32)
    line = base - 520 + 600 * np.exp(-((xs - dip_x) / (W * 1.35)) ** 2) - 36 * np.sin(xs / 230) * np.cos(xs / 870)
    rgb = S.paint(TW, H, 0.02, dip_x, float(line.max()), reach=W * 5)
    ys = np.arange(H, dtype=np.float32)[:, None]
    below = (ys > line[None, :])[..., None]
    depth = np.clip((ys - line[None, :]) / 900, 0, 1)[..., None]
    fill = np.array((16, 60, 64), np.float32) * (1 - depth) + np.array((6, 14, 26), np.float32) * depth
    canvas = to_image(np.where(below, fill, rgb))
    zone_top, zone_bottom = float(line.max()) - 230, float(line.max()) + 20
    blur_layer(canvas, lambda d: d.rectangle((0, zone_top, TW, zone_bottom), fill=MINT + (40,)), 2)
    d = ImageDraw.Draw(canvas)
    for y in (zone_top, zone_bottom):
        for x in range(0, TW, 60):
            d.line([(x, y), (x + 34, y)], fill=MINT + (150,), width=5)
    pts = [(float(x), float(line[x])) for x in range(0, TW, 12)]
    blur_layer(canvas, lambda d: d.line(pts, fill=MINT + (160,), width=40, joint="curve"), 18)
    ImageDraw.Draw(canvas).line(pts, fill=MINT + (255,), width=9, joint="curve")
    return canvas


# --- 7 · Liquid Light -----------------------------------------------------------------------------------------

def liquid_light():
    """The icon's colors melted into light, in the spirit of iOS's Liquid Glass: deep navy with slow, blurred pools of
    amber (his eyes), orange (his beak), mint (the app's green) and feather blue drifting across the set, a fine grain
    on top so it reads as a material, not a gradient."""
    canvas = to_image(gradient([(0, (8, 18, 34)), (1, (12, 26, 46))]))
    rng = random.Random(9)
    small = Image.new("RGBA", (TW // 8, H // 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(small)
    palette = [AMBER, (250, 130, 50), MINT, (120, 170, 230), (255, 200, 120)]
    for k in range(40):
        x, y = rng.uniform(0, TW) / 8, rng.uniform(H * 0.42, H * 1.1) / 8
        r = rng.uniform(380, 820) / 8
        d.ellipse((x - r, y - r * 0.8, x + r, y + r * 0.8), fill=palette[k % len(palette)] + (rng.randint(95, 150),))
    canvas.alpha_composite(small.filter(ImageFilter.GaussianBlur(30)).resize((TW, H), Image.BICUBIC))
    xs, ys = grid()
    sheen = (0.06 * np.clip(1 - ys / H, 0, 1) ** 3)[..., None]
    noise = np.random.default_rng(1).normal(0, 3.2, (H, TW, 1)).astype(np.float32)
    rgb = np.asarray(canvas.convert("RGB"), np.float32) * (1 - sheen) + 255 * sheen + noise
    return to_image(rgb)


# --- 8 · The Flock --------------------------------------------------------------------------------------------

def the_flock():
    """Tone on tone, like an Apple wallpaper: the whole set is a calm pattern of tiny owl faces, the icon reduced to two
    rings and a beak, drawn in a navy only a little lighter than the ground. Here and there one has its amber eyes
    open: the anonymous flock, watching with you."""
    canvas = to_image(gradient([(0, (8, 20, 38)), (1, (12, 28, 50))]))
    d = ImageDraw.Draw(canvas)
    rng = random.Random(14)
    step = 150
    for row, y in enumerate(range(80, H + step, step)):
        for x in range(60 + (row % 2) * step // 2, TW + step, step):
            lit = rng.random() < 0.045 and y > H * 0.3
            r = 22
            for ex in (x - 26, x + 26):
                if lit:
                    d.ellipse((ex - r - 6, y - r - 6, ex + r + 6, y + r + 6), fill=(255, 190, 60, 40))
                    d.ellipse((ex - r, y - r, ex + r, y + r), fill=AMBER + (255,))
                    d.ellipse((ex - 9, y - 9, ex + 9, y + 9), fill=(8, 16, 30, 255))
                else:
                    d.ellipse((ex - r, y - r, ex + r, y + r), outline=(44, 76, 112, 255), width=5)
            d.polygon([(x - 9, y + 20), (x + 9, y + 20), (x, y + 36)], fill=((250, 150, 40, 255) if lit else (44, 76, 112, 255)))
    fade = Image.new("RGBA", (TW, 900), (8, 20, 38, 0))
    fade.putalpha(Image.fromarray(np.repeat(np.linspace(235, 0, 900)[:, None], TW, axis=1).astype(np.uint8), "L"))
    canvas.alpha_composite(fade)
    return canvas


# --- 9 · Ribbons ----------------------------------------------------------------------------------------------

def ribbons():
    """Silky bands of the app's mint and the icon's feather blue and amber, flowing across all nine images like a
    macOS wallpaper, one continuous movement from the first swipe to the last, with a price line's rhythm in their
    curves."""
    rgb = gradient([(0, (6, 16, 32)), (1, (10, 24, 44))])
    xs = np.arange(TW, dtype=np.float32)
    ys = np.arange(H, dtype=np.float32)[:, None]
    for base, amp, phase, color, alpha, thick in [(0.58, 230, 0.0, MINT, 0.85, 170), (0.66, 260, 1.4, (90, 160, 220), 0.6, 210),
                                                   (0.74, 200, 2.6, AMBER, 0.55, 150), (0.84, 240, 3.7, (40, 120, 140), 0.7, 260)]:
        center = H * base + amp * np.sin(xs / 1400 + phase) + 0.3 * amp * np.sin(xs / 380 + phase * 2)
        dist = (ys - center[None, :]) / thick
        body = np.exp(-dist ** 2 * 1.6)
        edge = np.exp(-((ys - (center[None, :] - thick * 0.75)) / 10) ** 2) * 0.6
        a = np.clip(body * alpha + edge * alpha * 0.5, 0, 1)[..., None]
        shade = 0.75 + 0.25 * np.clip(-dist, -1, 1)[..., None]
        rgb = rgb * (1 - a) + np.array(color, np.float32) * shade * a
    canvas = to_image(rgb)
    stars(canvas, 120, 0, 0.4, seed=2, level=0.5)
    return canvas


# --- 10 · Golden Hour -----------------------------------------------------------------------------------------

def golden_hour():
    """The header video's most beautiful moment, held: one enormous low sun spanning images 4 to 6, its amber the
    color of Dippy's eyes, the sky fading from navy at the top (for the headlines) through rose to gold, with long
    soft light streaks. Warm and optimistic; nothing else in the store looks like it."""
    sun_x, horizon = W * 5, H - 300
    rgb = S.paint(TW, H, 0.03, sun_x, horizon, reach=W * 7)
    xs, ys = grid()
    streak = (0.07 * (0.5 + 0.5 * np.sin(ys / 38 + np.sin(xs / 900))) * np.clip((ys - H * 0.45) / (H * 0.5), 0, 1))[..., None]
    canvas = to_image(rgb * (1 - streak) + np.array((255, 200, 140), np.float32) * streak)
    # The huge sun, drawn small and scaled up so its bloom stays soft and cheap.
    disc, halo = S.sun_colors(0.0)
    k = 8
    small = Image.new("RGBA", (TW // k, H // k), (0, 0, 0, 0))
    sd = ImageDraw.Draw(small)
    sx, sy, r = sun_x / k, (horizon + 260) / k, 900 / k
    sd.ellipse((sx - r * 1.8, sy - r * 1.8, sx + r * 1.8, sy + r * 1.8), fill=halo[:3] + (90,))
    small = small.filter(ImageFilter.GaussianBlur(r * 0.5))
    canvas.alpha_composite(small.resize((TW, H), Image.BICUBIC))
    C.aa_shapes(canvas, lambda d, kk: d.ellipse(((sun_x - 900) * kk, (horizon + 260 - 900) * kk, (sun_x + 900) * kk, (horizon + 260 + 900) * kk), fill=255), disc)
    canvas.alpha_composite(to_image(gradient([(0, (40, 22, 40)), (1, (14, 10, 22))], height=300)), (0, horizon))
    return canvas


# --- 11 · Blueprint -------------------------------------------------------------------------------------------

def blueprint():
    """Precise and trustworthy: the icon's navy as drafting paper, a fine grid, a hand-drafted price line across the
    set with its dips circled in amber like an analyst's notes. Says 'serious tool' while Dippy keeps it friendly."""
    rgb = gradient([(0, (12, 32, 58)), (1, (8, 24, 44))])
    xs, ys = grid()
    minor = ((xs % 60 < 2) | (ys % 60 < 2)).astype(np.float32) * 0.07
    major = ((xs % 300 < 3) | (ys % 300 < 3)).astype(np.float32) * 0.14
    canvas = to_image(rgb + (minor + major)[..., None] * np.array((140, 200, 255), np.float32))
    d = ImageDraw.Draw(canvas)
    pts = [(x, H * 0.66 - 320 * math.sin(x / 1300) - 120 * math.sin(x / 330) - 50 * math.sin(x / 97)) for x in range(0, TW, 30)]
    d.line(pts, fill=(200, 230, 255, 230), width=11, joint="curve")
    font = C.font(C.ROUNDED, 34, "Semibold")
    for k in range(1, len(pts) - 1):
        (_, y0), (x1, y1), (_, y2) = pts[k - 1], pts[k], pts[k + 1]
        if y1 > y0 and y1 > y2 and y1 > H * 0.7:
            d.ellipse((x1 - 70, y1 - 70, x1 + 70, y1 + 70), outline=AMBER + (240,), width=8)
            d.line([(x1 + 50, y1 + 50), (x1 + 120, y1 + 140)], fill=AMBER + (200,), width=4)
            d.text((x1 + 126, y1 + 130), "dip", font=font, fill=AMBER + (230,))
    return canvas


# --- 12 · First Light (light) ---------------------------------------------------------------------------------

def first_light():
    """Dawn, light and fresh, the one light sky: pale feather-white at the top for navy headlines, warming to peach at
    the horizon where a soft white-gold sun has just cleared it. Calm and hopeful: the start of a good investing day."""
    xs, ys = grid()
    rgb = gradient([(0, (246, 249, 252)), (0.55, (234, 241, 248)), (0.82, (252, 226, 206)), (1, (255, 214, 180))])
    sun_x, horizon = W * 1.3, H - 260
    glow = np.exp(-(((xs - sun_x) / (W * 2.2)) ** 2 + ((ys - horizon) / (H * 0.35)) ** 2))[..., None]
    canvas = to_image(rgb * (1 - glow * 0.45) + np.array((255, 196, 140), np.float32) * glow * 0.45)
    C.sun_disc(canvas, sun_x, horizon - 120, 110, 0.12)
    ground = to_image(gradient([(0, (214, 224, 236)), (1, (196, 210, 226))], height=260))
    mask = Image.new("L", (TW, 260), 0)
    ImageDraw.Draw(mask).polygon([(0, 30)] + [(x, 24 + 16 * math.sin(x / 500)) for x in range(0, TW + 40, 40)] + [(TW, 260), (0, 260)], fill=255)
    ground.putalpha(mask)
    canvas.alpha_composite(ground, (0, horizon))
    return canvas


CONCEPTS = [
    ("01-iris", "Iris", iris, False),
    ("02-feather-light", "Feather Light", feather_light, True),
    ("03-day-in-a-swipe", "A Day in a Swipe", day_in_a_swipe, False),
    ("04-night-watch", "Night Watch", night_watch, False),
    ("05-orbit", "Orbit", orbit, False),
    ("06-the-dip", "The Dip", the_dip, False),
    ("07-liquid-light", "Liquid Light", liquid_light, False),
    ("08-the-flock", "The Flock", the_flock, False),
    ("09-ribbons", "Ribbons", ribbons, False),
    ("10-golden-hour", "Golden Hour", golden_hour, False),
    ("11-blueprint", "Blueprint", blueprint, False),
    ("12-first-light", "First Light", first_light, True),
]


def render(raw, marketing, names=None):
    out = marketing / "Concepts" / "Backgrounds"
    out.mkdir(parents=True, exist_ok=True)
    for key, title, make, light in CONCEPTS:
        if names and key not in names:
            continue
        canvas = make()
        white, mint = C.WHITE, C.MINT
        if light:
            # Light worlds take the app's light-mode type: navy headlines with deep green highlights.
            C.WHITE, C.MINT = NAVY, GREEN
        try:
            shots = F.final_set(raw, marketing, canvas=canvas)
        finally:
            C.WHITE, C.MINT = white, mint
        folder = out / key
        folder.mkdir(exist_ok=True)
        for n, shot in enumerate(shots, 1):
            shot.save(folder / f"{n:02d}.png")
        strip(shots, title).save(out / f"{key}.png")
        print("rendered", key, flush=True)
    rows = [(t, [Image.open(out / k / f"{n:02d}.png").convert("RGB") for n in range(1, 7)]) for k, t, _, _ in CONCEPTS if (out / k).exists()]
    overview(rows, out / "overview.png")


def strip(shots, title, h=900, gap=24):
    w = round(W * h / H)
    sheet = Image.new("RGB", (len(shots) * (w + gap) + gap, h + 130), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    d.text((gap, 30), title, font=C.font(C.ROUNDED, 60, "Heavy"), fill=(0, 0, 0))
    for n, shot in enumerate(shots):
        tile = shot.resize((w, h), Image.LANCZOS)
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, h), radius=28, fill=255)
        sheet.paste(tile, (gap + n * (w + gap), 110), mask)
    return sheet


def overview(rows, path, h=520, gap=14):
    w = round(W * h / H)
    count = math.ceil(len(rows) / 2)
    sheet = Image.new("RGB", (2 * (6 * (w + gap) + 60), count * (h + 80) + 20), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for r, (title, shots) in enumerate(rows):
        col, row = r % 2, r // 2
        ox, oy = 30 + col * (6 * (w + gap) + 60), 20 + row * (h + 80)
        d.text((ox, oy), f"{r + 1} · {title}", font=C.font(C.ROUNDED, 36, "Heavy"), fill=(0, 0, 0))
        for n, shot in enumerate(shots):
            tile = shot.resize((w, h), Image.LANCZOS)
            mask = Image.new("L", (w, h), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, h), radius=18, fill=255)
            sheet.paste(tile, (ox + n * (w + gap), oy + 52), mask)
    sheet.save(path)


if __name__ == "__main__":
    render(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:] or None)
