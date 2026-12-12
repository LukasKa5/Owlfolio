"""Brand worlds without the sun and moon: twelve backgrounds built from Dippy himself (his white plumage, the chest
chevrons, the wing shapes, his amber eyes) and from where snowy owls really live (snow, the Arctic, the aurora), plus
a few made of the app's own idea, the price line. Each world is shown as one system: the App Store images 1 to 6,
the website's hero (which is also the header video's first frame) and the icon on it.

Run:  python3 Marketing/ScreenshotStudio/world_concepts.py Marketing/ScreenshotStudio/Raw Marketing [keys...]
Writes Marketing/Concepts/Worlds/<key>.png (a board per world), <key>/01-06.png and overview.png.
"""

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import compose as C
import store_final as F

Image.MAX_IMAGE_PIXELS = None

W, H, N = F.W, F.H, 9
NAVY = (10, 27, 46)
INK = (14, 32, 56)
AMBER = (255, 178, 36)
BEAK = (250, 150, 40)
MINT = (47, 230, 160)
GREEN = (6, 125, 85)
FEATHER = (238, 243, 248)
WING = (200, 213, 228)
CHEVRON = (168, 184, 204)
HERO = (2400, 1350)


def to_image(rgb):
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def column(height, stops):
    t = np.linspace(0, 1, height, dtype=np.float32)
    out = np.zeros((height, 3), np.float32)
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        k = np.clip((t - a) / max(b - a, 1e-6), 0, 1)[:, None]
        inside = ((t >= a) & (t <= b))[:, None]
        out = np.where(inside, np.array(ca, np.float32) * (1 - k) + np.array(cb, np.float32) * k, out)
    return out


def gradient(width, height, stops):
    return np.repeat(column(height, stops)[:, None, :], width, axis=1)


def fade_mask(width, height, start, end):
    """0 above `start`, 1 below `end`, smooth between: keeps patterns out from behind the headlines."""
    t = np.clip((np.arange(height, dtype=np.float32) - start) / max(end - start, 1), 0, 1)
    t = t * t * (3 - 2 * t)
    return Image.fromarray(np.repeat((t * 255)[:, None], width, axis=1).astype(np.uint8), "L")


def grain(rgb, amount=2.5, seed=1):
    return rgb + np.random.default_rng(seed).normal(0, amount, rgb.shape[:2] + (1,)).astype(np.float32)


def text_clear(width, height):
    """On the wide website frame, a soft clearing behind the headline and text on the left; 1 everywhere else."""
    if width <= height:
        return np.ones((height, width), np.float32)
    ys, xs = np.mgrid[0:height, 0:width].astype(np.float32)
    clear = np.exp(-((xs - width * 0.16) / (width * 0.34)) ** 4 - ((ys - height * 0.5) / (height * 0.4)) ** 4)
    return 1 - clear


def chevrons(d, x, y, s, color, width=None):
    """The two little v's on Dippy's chest in the icon."""
    width = width or max(2, round(s * 0.32))
    for cx in (x - s * 1.15, x + s * 1.15):
        d.line([(cx - s, y - s * 0.45), (cx, y + s * 0.2), (cx + s, y - s * 0.45)], fill=color, width=width, joint="curve")


# --- Plumage, light and dark ----------------------------------------------------------------------------------

def scallops(width, height, u, ground, tip, base, shade, start, chev, glow=None, R=125, marks=None):
    canvas = to_image(gradient(width, height, ground))
    layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    R = R * u
    dx, dy = R * 1.9, R * 0.66
    rng = random.Random(4)
    rows = []
    y = height + R
    while y > start - 2 * R:
        rows.append(y)
        y -= dy
    for n, y in enumerate(rows):
        off = (n % 2) * dx / 2
        x = -dx + off
        while x < width + dx:
            d.ellipse((x - R * 1.04, y - R + 16 * u, x + R * 1.04, y + R + 16 * u), fill=shade)
            d.ellipse((x - R, y - R, x + R, y + R), fill=tip)
            d.ellipse((x - R * 0.9, y - R * 1.1, x + R * 0.9, y + R * 0.72), fill=base)
            if marks:
                app_chevron(d, x, y + R * 0.5, marks[0] * u, marks[1])
            elif rng.random() < 0.16:
                chevrons(d, x, y + R * 0.42, 15 * u, chev)
            x += dx
    layer = layer.filter(ImageFilter.GaussianBlur(1.6 * u))
    alpha = np.minimum(np.asarray(layer.getchannel("A")), np.asarray(fade_mask(width, height, start, start + 700 * u)))
    canvas.paste(layer, (0, 0), Image.fromarray((alpha * text_clear(width, height)).astype(np.uint8)))
    if glow:
        rgb = np.asarray(canvas.convert("RGB"), np.float32)
        ys, xs = np.mgrid[0:height, 0:width].astype(np.float32)
        g = np.exp(-((ys - height * 0.95) / (height * 0.35)) ** 2)[..., None] * glow[1]
        canvas = to_image(rgb * (1 - g) + np.array(glow[0], np.float32) * g)
    return canvas


def plumage(width, height, u, tile):
    """Dippy's chest, up close: soft rounded feathers overlapping like shingles, each with the faintest blue edge, the
    icon's chevrons on a few of them. White fading up into a clean top for navy headlines."""
    return scallops(width, height, u, [(0, (252, 253, 255)), (1, (240, 245, 250))], (214, 224, 236, 255),
                    (250, 252, 255, 255), (190, 204, 222, 255), height * 0.36, (170, 186, 206, 255))


def night_plumage(width, height, u, tile):
    """The same feathers at night, navy on navy like an Apple wallpaper, with a mint glow rising from below where
    the devices stand."""
    return scallops(width, height, u, [(0, (8, 20, 38)), (1, (12, 28, 50))], (30, 56, 88, 255), (15, 34, 60, 255),
                    (6, 14, 28, 255), height * 0.34, (44, 76, 112, 255), glow=(MINT, 0.10))


# --- One feather ----------------------------------------------------------------------------------------------

def one_feather(width, height, u, tile):
    """A single enormous feather sweeping across the whole set, every barb drawn, white on a pale feather-blue
    ground. Swiping travels along its shaft."""
    canvas = to_image(grain(gradient(width, height, [(0, (246, 249, 252)), (0.5, (234, 240, 247)), (1, (214, 225, 238))]), 1.5))
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd, d = ImageDraw.Draw(shadow), ImageDraw.Draw(layer)
    rng = random.Random(8)
    # The shaft: a long gentle curve from low left to the right.
    L = width + 2 * tile * 0.6
    def shaft(t):
        x = -tile * 0.6 + t * L
        y = height * (0.9 - 0.22 * t) - 260 * u * math.sin(t * math.pi * 1.3)
        return x, y
    steps = int(L / (7 * u))
    split = 0.0
    pts = [shaft(k / steps) for k in range(steps + 1)]
    for k in range(1, steps):
        t = k / steps
        (x0, y0), (x1, y1) = pts[k - 1], pts[k + 1]
        tx, ty = (x1 - x0), (y1 - y0)
        n = math.hypot(tx, ty)
        tx, ty = tx / n, ty / n
        vane = (0.25 + 0.75 * math.sin(math.pi * min(1, t * 1.05)) ** 0.6) * 620 * u
        if rng.random() < 0.012:
            split = rng.uniform(0.04, 0.09)
        split = max(0.0, split - 0.0015)
        x, y = pts[k]
        for side in (-1, 1):
            a = math.radians(38 + 10 * side + rng.uniform(-2, 2)) + split * 6 * side
            # The barb leans back along the shaft and curls a little at its tip.
            ca, sa = math.cos(a), math.sin(a)
            dxb, dyb = -tx * ca - (-ty * side) * sa, -ty * ca - (tx * side) * sa
            dxb, dyb = -dxb, -dyb
            l = vane * (0.94 + rng.uniform(-0.05, 0.05)) * (1.0 if side == -1 else 0.78)
            mid = (x + dxb * l * 0.55, y + dyb * l * 0.55)
            end = (x + dxb * l + tx * l * 0.12, y + dyb * l + ty * l * 0.12)
            alpha = round(150 + 80 * rng.random())
            sd.line([(x, y + 14 * u), (mid[0], mid[1] + 14 * u), (end[0], end[1] + 14 * u)], fill=(120, 146, 180, 70), width=max(2, round(4 * u)))
            d.line([(x, y), mid, end], fill=(255, 255, 255, alpha), width=max(2, round(4 * u)), joint="curve")
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(10 * u)))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(0.6)))
    ImageDraw.Draw(canvas).line(pts[::3], fill=(255, 255, 255, 255), width=max(3, round(14 * u)), joint="curve")
    return canvas


# --- Amber ----------------------------------------------------------------------------------------------------

def amber(width, height, u, tile):
    """Bold and warm, the one world nothing else in Finance looks like: the whole set in the amber of Dippy's eyes,
    with the iris's fine fibres radiating from far below and navy type, exactly the icon's contrast."""
    rgb = gradient(width, height, [(0, (255, 196, 70)), (1, (247, 156, 30))])
    ys, xs = np.mgrid[0:height, 0:width].astype(np.float32)
    cx = (np.floor(xs / tile) + 0.5) * tile
    cy = height * 1.25
    a = np.arctan2(ys - cy, xs - cx)
    r = np.sqrt((xs - cx) ** 2 + (ys - cy) ** 2) / height
    fibres = 0.5 + 0.5 * np.sin(a * 140 + np.sin(a * 17) * 3)
    k = (0.05 * fibres * np.clip((1.05 - r) * 2, 0, 1))[..., None]
    rgb = rgb * (1 - k) + np.array((200, 100, 10), np.float32) * k
    ring = np.exp(-((r - 0.62) / 0.01) ** 2)[..., None] * 0.18
    rgb = rgb * (1 - ring) + np.array((255, 230, 160), np.float32) * ring
    return to_image(grain(rgb, 1.8))


# --- Snow paper -----------------------------------------------------------------------------------------------

def chevron_paper(width, height, u, tile):
    """As quiet as Apple's product pages: warm white paper, and scattered across it the icon's little chevron pairs
    in feather blue, a few in amber, thinning out toward the headlines."""
    canvas = to_image(grain(gradient(width, height, [(0, (251, 251, 252)), (1, (241, 244, 248))]), 1.4))
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    rng = random.Random(21)
    step = 150 * u
    y = height * 0.3
    row = 0
    while y < height + step:
        x = -step + (row % 2) * step / 2
        while x < width + step:
            p = min(1, (y - height * 0.3) / (height * 0.35))
            if rng.random() < 0.25 + 0.6 * p:
                c = AMBER + (230,) if rng.random() < 0.04 else (186, 200, 218, round(120 + 120 * p))
                chevrons(d, x + rng.uniform(-30, 30) * u, y + rng.uniform(-20, 20) * u, 17 * u, c)
            x += step
        y += step * 0.62
        row += 1
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(0.8)))
    return canvas


# --- Mint glass -----------------------------------------------------------------------------------------------

def mint_glass(width, height, u, tile):
    """Light frosted glass in the app's green family: big soft pools of mint, sea-teal and feather blue under a
    milky surface, a fine grain so it reads as a material. Fresh, modern, iOS 26 in spirit."""
    k = 10
    small = Image.new("RGBA", (width // k, height // k), (247, 251, 250, 255))
    d = ImageDraw.Draw(small)
    rng = random.Random(5)
    palette = [(150, 240, 205), (120, 215, 210), (190, 214, 240), (210, 250, 230), (255, 226, 170)]
    for n in range(int(width / tile * 6)):
        x, y = rng.uniform(0, width) / k, rng.uniform(height * 0.45, height * 1.15) / k
        r = rng.uniform(360, 760) * u / k
        d.ellipse((x - r, y - r * 0.8, x + r, y + r * 0.8), fill=palette[n % len(palette)] + (rng.randint(150, 220),))
    canvas = small.filter(ImageFilter.GaussianBlur(40 * u)).resize((width, height), Image.BICUBIC)
    rgb = np.asarray(canvas.convert("RGB"), np.float32)
    top = column(height, [(0, (1,)), (0.4, (0.85,)), (0.7, (0.0,)), (1, (0.0,))])[:, :1][:, None, :]
    rgb = rgb * (1 - top) + np.array((250, 252, 252), np.float32) * top
    return to_image(grain(rgb, 2.2))


# --- Topography -----------------------------------------------------------------------------------------------

def topography(width, height, u, tile):
    """A contour map whose terrain is made of price lines: fine navy-blue lines, every fifth one brighter, and the
    deepest basins (the dips) glowing mint. Precise, a little nerdy, unmistakably a tool for investors."""
    k = 2
    w2, h2 = width // k, height // k
    ys, xs = np.mgrid[0:h2, 0:w2].astype(np.float32) * k
    s = 1 / u
    hmap = (np.sin(xs * s / 1300 + np.sin(ys * s / 900)) * 1.0 + np.sin(ys * s / 700 + xs * s / 2100) * 0.8
            + np.sin((xs * s + ys * s * 0.6) / 450) * 0.35 + np.cos(xs * s / 260 - ys * s / 610) * 0.12)
    hmap -= 1.5 * np.exp(-(((xs % tile) - tile * 0.5) ** 2 / (tile * 0.3) ** 2 + (ys - height * 0.8) ** 2 / (height * 0.2) ** 2))
    levels = hmap * 7
    f = np.abs(levels - np.round(levels))
    px = 1.3 / (np.sqrt(np.gradient(levels, axis=0) ** 2 + np.gradient(levels, axis=1) ** 2) + 1e-4) / k
    line = np.clip(1 - f * px, 0, 1)
    major = (np.mod(np.round(levels), 5) == 0)
    deep = np.clip((-hmap - 1.4) / 0.8, 0, 1)
    rgb = gradient(w2, h2, [(0, (8, 20, 38)), (1, (12, 30, 52))])
    show = np.asarray(fade_mask(w2, h2, h2 * 0.18, h2 * 0.5), np.float32)[..., None] / 255
    col = np.where(major[..., None], np.array((90, 150, 200), np.float32), np.array((40, 72, 108), np.float32))
    col = col * (1 - deep[..., None]) + np.array(MINT, np.float32) * deep[..., None]
    a = (line * np.where(major, 0.9, 0.6))[..., None] * show
    rgb = rgb * (1 - a) + col * a
    glow = (deep * 0.12)[..., None] * show
    rgb = rgb * (1 - glow) + np.array(MINT, np.float32) * glow
    return to_image(rgb).resize((width, height), Image.BICUBIC)


# --- Wingspan -------------------------------------------------------------------------------------------------

def wingspan(width, height, u, tile):
    """Every image sits inside Dippy: the icon's soft white body with its two feather-blue wings curving in from the
    sides at the bottom and the chest chevrons under the device, so each screenshot reads like a page of the icon."""
    canvas = to_image(gradient(width, height, [(0, (246, 249, 252)), (1, (234, 240, 247))]))
    d = ImageDraw.Draw(canvas)
    for i in range(round(width / tile)):
        ox = i * tile
        r = min(tile * 0.9, height * 0.5)
        for sx in (ox - r * 0.62, ox + tile + r * 0.62):
            cy = height * 0.98 + r * 0.2
            d.ellipse((sx - r, cy - r * 1.55, sx + r, cy + r * 1.55), fill=WING + (255,))
            d.ellipse((sx - r * 0.97 + (8 if sx < ox else -8) * u, cy - r * 1.52, sx + r * 0.97 + (8 if sx < ox else -8) * u, cy + r * 1.52), fill=(212, 223, 236, 255))
        chevrons(d, ox + tile / 2, height - 120 * u, 34 * u, CHEVRON + (255,))
    return canvas


# --- Aurora ---------------------------------------------------------------------------------------------------

def aurora(width, height, u, tile):
    """Where snowy owls really live: an Arctic night with the northern lights in the app's mint and teal rippling
    across the whole set, a few stars, and soft snow drifts at the bottom. Night without a moon."""
    rgb = gradient(width, height, [(0, (5, 12, 26)), (0.6, (10, 26, 46)), (1, (14, 34, 56))])
    k = 4
    xs = np.arange(width // k, dtype=np.float32) * k
    ys = np.arange(height // k, dtype=np.float32)[:, None] * k
    acc = np.zeros((height // k, width // k, 3), np.float32)
    for base, amp, phase, color, strength in [(0.42, 200, 0.0, MINT, 1.0), (0.5, 260, 2.1, (40, 190, 200), 0.7), (0.36, 150, 4.0, (130, 120, 230), 0.35)]:
        curve = height * base + amp * u * np.sin(xs / (1500 * u) + phase) + 70 * u * np.sin(xs / (330 * u) + phase * 3)
        below = (ys - curve[None, :])
        curtain = np.where(below > 0, np.exp(-below / (90 * u)), np.exp(below / (520 * u)))
        rays = 0.85 + 0.15 * np.sin(xs / (55 * u) + np.sin(xs / (260 * u)) * 3)[None, :]
        acc += (curtain * rays * strength)[..., None] * np.array(color, np.float32) * 0.55
    rgb = rgb + np.asarray(Image.fromarray(np.clip(acc, 0, 255).astype(np.uint8)).resize((width, height), Image.BICUBIC), np.float32)
    canvas = to_image(rgb)
    rng = random.Random(3)
    d = ImageDraw.Draw(canvas)
    for _ in range(int(width / tile * 40)):
        x, y, r = rng.uniform(0, width), rng.uniform(0, height * 0.5), rng.choice([2, 3, 4]) * u
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, rng.randint(60, 170)))
    snow = to_image(gradient(width, round(420 * u), [(0, (196, 212, 230)), (1, (150, 172, 200))]))
    mask = Image.new("L", snow.size, 0)
    ImageDraw.Draw(mask).polygon([(0, 80 * u)] + [(x, (70 + 40 * math.sin(x / (700 * u)) + 20 * math.sin(x / (230 * u))) * u) for x in range(0, width + 40, 40)] + [(width, snow.height), (0, snow.height)], fill=255)
    snow.putalpha(mask.filter(ImageFilter.GaussianBlur(2)))
    canvas.alpha_composite(snow, (0, height - snow.height))
    return canvas


# --- Snowfield ------------------------------------------------------------------------------------------------

def snowfield(width, height, u, tile):
    """A bright Arctic morning, all white and ice-blue: soft snow drifts layered at the bottom, slow flakes in the
    air. Dippy, a snowy owl, finally at home; calm and clean like a winter Apple ad."""
    canvas = to_image(gradient(width, height, [(0, (232, 241, 250)), (0.6, (244, 248, 252)), (1, (255, 255, 255))]))
    for n, (base, color, amp) in enumerate([(0.74, (214, 226, 240), 70), (0.82, (230, 238, 247), 60), (0.9, (250, 252, 255), 40)]):
        layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        pts = [(x, height * base + amp * u * math.sin(x / (900 * u) + n * 2) + amp * 0.4 * u * math.sin(x / (310 * u) + n)) for x in range(0, width + 40, 40)]
        ImageDraw.Draw(layer).polygon([(0, height)] + pts + [(width, height)], fill=(150, 175, 205, 90))
        canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(30 * u)), (0, round(-18 * u)))
        layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).polygon([(0, height)] + pts + [(width, height)], fill=color + (255,))
        canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(1)))
    flakes = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(flakes)
    rng = random.Random(12)
    for _ in range(int(width / tile * 60)):
        x, y, r = rng.uniform(0, width), rng.uniform(0, height), rng.uniform(3, 9) * u
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, 230))
        d.ellipse((x - r - 1, y - r - 1, x + r + 1, y + r + 1), outline=(170, 192, 218, 90), width=1)
    canvas.alpha_composite(flakes.filter(ImageFilter.GaussianBlur(1.2 * u)))
    return canvas


# --- Horizon line ---------------------------------------------------------------------------------------------

def horizon_line(width, height, u, tile):
    """Two colors and one line, the app's idea and nothing else: a clean white top for the headlines and, below a
    price line that runs through the whole set and dips in the middle, the icon's navy. A thin mint edge glows on
    the line; the devices stand across it."""
    xs = np.arange(width, dtype=np.float32)
    mid = width / 2
    line = height * 0.62 + 120 * u * np.sin(xs / (1100 * u)) + 40 * u * np.sin(xs / (240 * u)) + 260 * u * np.exp(-((xs - mid) / (tile * 1.2)) ** 2)
    ys = np.arange(height, dtype=np.float32)[:, None]
    top = gradient(width, height, [(0, (252, 253, 255)), (1, (236, 242, 248))])
    bottom = gradient(width, height, [(0, (16, 38, 64)), (1, (6, 16, 30))])
    t = np.clip((ys - line[None, :]) / 2.0 + 0.5, 0, 1)[..., None]
    rgb = top * (1 - t) + bottom * t
    canvas = to_image(rgb)
    pts = [(float(x), float(line[x])) for x in range(0, width, 10)]
    glow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).line(pts, fill=MINT + (170,), width=round(40 * u), joint="curve")
    canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(16 * u)))
    ImageDraw.Draw(canvas).line(pts, fill=MINT + (255,), width=round(8 * u), joint="curve")
    return canvas


# --- Paper layers ---------------------------------------------------------------------------------------------

def paper_layers(width, height, u, tile):
    """Cut paper in Dippy's whites and feather blues, five sheets stacked with real shadows, each edge a smoothed
    price line climbing out of a dip. Tactile and gentle, like a children's book drawn by Apple."""
    canvas = to_image(gradient(width, height, [(0, (250, 251, 253)), (1, (238, 243, 249))]))
    colors = [(222, 231, 242), (206, 219, 235), (190, 206, 226), (232, 239, 247), (248, 250, 253)]
    for n, color in enumerate(colors):
        base = height * (0.56 + n * 0.085)
        pts = [(x, base + 90 * u * math.sin(x / (1200 * u) + n * 1.7) + 34 * u * math.sin(x / (380 * u) + n * 2.9)
                - 50 * u * math.cos(x / (170 * u) + n)) for x in range(-40, width + 80, 40)]
        poly = [(-40, height + 10)] + pts + [(width + 80, height + 10)]
        shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ImageDraw.Draw(shadow).polygon([(x, y + 14 * u) for x, y in poly], fill=(70, 96, 130, 70))
        canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(22 * u)))
        ImageDraw.Draw(canvas).polygon(poly, fill=color + (255,))
    return to_image(grain(np.asarray(canvas.convert("RGB"), np.float32), 1.6))


# --- Dippy's chest: the app's own feathers ---------------------------------------------------------------------

BODY = (236, 242, 247)
WING_FILL = (198, 211, 225)
MARK = (178, 193, 210)


def app_chevron(d, x, y, s, color):
    """One chevron exactly as Dippy wears it: half-width `s`, a shallow v, a thick stroke with round caps."""
    w = max(2, round(s * 0.42))
    pts = [(x - s, y - s * 0.38), (x, y + s * 0.4), (x + s, y - s * 0.38)]
    d.line(pts, fill=color, width=w, joint="curve")
    for px, py in pts:
        d.ellipse((px - w / 2, py - w / 2, px + w / 2, py + w / 2), fill=color)


def masked(canvas, layer):
    a = np.asarray(layer.getchannel("A"), np.float32) * text_clear(canvas.width, canvas.height)
    layer.putalpha(Image.fromarray(a.astype(np.uint8)))
    canvas.alpha_composite(layer)


def chest(width, height, u, tile):
    """Standing in front of Dippy, with room to breathe: his body's own pale color, and his chest chevrons (exactly
    as the app and the icon draw them) all one size on an even grid, fading in under the headlines.
    Nothing else."""
    canvas = to_image(grain(gradient(width, height, [(0, (250, 252, 254)), (0.45, BODY), (1, (228, 235, 243))]), 1.2))
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # One size and one even grid, every row level: the marks only fade in, they never change size or place.
    sz = 26 * u
    dx, dy = sz * 6.2, sz * 3.6
    top = height * 0.3
    row = 0
    y = top
    while y < height + dy:
        fade = min(1, (y - top) / (height * 0.28))
        fade = fade * fade * (3 - 2 * fade)
        x = dx / 2 + (row % 2) * dx / 2 - dx
        while x < width + dx:
            app_chevron(d, x, y, sz, MARK + (round(255 * fade),))
            x += dx
        y += dy
        row += 1
    masked(canvas, layer.filter(ImageFilter.GaussianBlur(0.7)))
    return canvas


def soft_down(width, height, u, tile):
    """Dippy's plumage, the way the app draws him: big, barely-there rounded feathers in his body's whites, each
    one carrying a single chevron from his chest in the app's exact stroke. Depth from the feathers, character
    from the marks, and all of it quiet enough for the phones to stay the stars. Fades out under the headlines."""
    return scallops(width, height, u, [(0, (251, 252, 254)), (0.5, (243, 247, 251)), (1, (232, 239, 246))],
                    (224, 232, 241, 255), (246, 249, 252, 255), (211, 222, 235, 255), height * 0.32, None,
                    R=150, marks=(24, MARK + (255,)))


def soft_down_night(width, height, u, tile):
    """The same feathers after dark, for the website at night, Dark Mode and the header video's evening: navy
    plumage a breath lighter than the ground, chevrons in the app's night blue, a faint mint light from below."""
    return scallops(width, height, u, [(0, (8, 20, 38)), (1, (12, 28, 50))], (24, 46, 76, 255), (14, 32, 56, 255),
                    (6, 14, 28, 255), height * 0.32, None, glow=(MINT, 0.07), R=150, marks=(24, (44, 74, 108, 255)))

LIGHT = (NAVY, GREEN)
DARK = (C.WHITE, C.MINT)
WORLDS = [
    ("01-plumage", "Plumage", plumage, LIGHT),
    ("02-night-plumage", "Night Plumage", night_plumage, DARK),
    ("03-one-feather", "One Feather", one_feather, LIGHT),
    ("04-wingspan", "Wingspan", wingspan, LIGHT),
    ("05-amber", "Amber", amber, (NAVY, (150, 60, 0))),
    ("06-chevron-paper", "Chevron Paper", chevron_paper, LIGHT),
    ("07-snowfield", "Snowfield", snowfield, LIGHT),
    ("08-aurora", "Aurora", aurora, DARK),
    ("09-horizon-line", "Horizon Line", horizon_line, LIGHT),
    ("10-paper-layers", "Paper Layers", paper_layers, LIGHT),
    ("11-mint-glass", "Mint Glass", mint_glass, LIGHT),
    ("12-topography", "Topography", topography, DARK),
    ("13-chest", "Dippy's Chest", chest, LIGHT),
    ("14-soft-down", "Soft Down", soft_down, LIGHT),
    ("15-soft-down-night", "Soft Down · Night", soft_down_night, DARK),
]


def with_type(colors, work):
    white, mint = C.WHITE, C.MINT
    C.WHITE, C.MINT = colors
    try:
        return work()
    finally:
        C.WHITE, C.MINT = white, mint


def hero(make, colors, raw, site):
    """The website's first screen in this world (also the header video's opening frame): nav, headline, the App
    Store button, the phone and Dippy waving."""
    w, h = HERO
    canvas = make(w, h, 0.62, w)
    d = ImageDraw.Draw(canvas)
    ink, accent = colors
    icon = Image.open(site / "icon-96.png").convert("RGBA").resize((64, 64), Image.LANCZOS)
    m = Image.new("L", icon.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, 63, 63), radius=15, fill=255)
    canvas.paste(icon, (140, 56), m)
    d.text((222, 70), "Owlfolio", font=C.font(C.ROUNDED, 38, "Bold"), fill=ink)
    nav = C.font(C.ROUNDED, 28, "Semibold")
    for n, item in enumerate(["Features", "Pro", "Support"]):
        d.text((1830 + n * 160, 76), item, font=nav, fill=ink + (190,))
    big = C.font(C.ROUNDED, 132, "Bold")
    d.text((140, 330), "Never miss", font=big, fill=ink)
    d.text((140, 475), "the dip.", font=big, fill=accent)
    body = C.font(C.ROUNDED, 36, "Medium")
    for n, line in enumerate(["Name the price you'd happily buy at. Dippy watches", "the market day and night and tells you the moment."]):
        d.text((144, 660 + n * 52), line, font=body, fill=ink + (200,))
    dark_ink = sum(ink) < 200
    pill_fill, pill_ink = ((10, 10, 12), (255, 255, 255)) if dark_ink else ((255, 255, 255), (10, 10, 12))
    d.rounded_rectangle((140, 820, 560, 940), radius=60, fill=pill_fill)
    d.text((240, 846), "Download on the", font=C.font(C.ROUNDED, 22, "Medium"), fill=pill_ink)
    d.text((240, 872), "App Store", font=C.font(C.ROUNDED, 44, "Bold"), fill=pill_ink)
    d.ellipse((176, 852, 226, 902), fill=pill_ink)
    phone = Image.open(site / "phone-home.webp").convert("RGBA")
    phone = phone.resize((round(phone.width * 1060 / phone.height), 1060), Image.LANCZOS)
    C.shadowed(canvas, phone, 1560, 210, blur=50, offset=30, opacity=120)
    owl = C.owl_image(raw, "wave", 300)
    canvas.alpha_composite(owl, (1560 - owl.width + 60, 420))
    return canvas


def icon_tile(make, site, size=900):
    """The icon on this world, the way it sits on the website and on the App Store page."""
    canvas = make(size, size, 0.5, size)
    icon = Image.open(site / "icon-512.png").convert("RGBA").resize((440, 440), Image.LANCZOS)
    m = Image.new("L", icon.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, 439, 439), radius=100, fill=255)
    icon.putalpha(m)
    C.shadowed(canvas, icon, (size - 440) // 2, (size - 440) // 2 - 30, blur=40, offset=24, opacity=110)
    return canvas


def rounded(img, w, h, radius):
    tile = img.convert("RGB").resize((w, h), Image.LANCZOS)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, h), radius=radius, fill=255)
    return tile, mask


def board(title, blurb, shots, hero_img, icon_img, number):
    sh, gap = 900, 24
    sw = round(W * sh / H)
    width = 6 * (sw + gap) + gap
    hh = 900
    hw = round(HERO[0] * hh / HERO[1])
    sheet = Image.new("RGB", (width, 150 + sh + gap + hh + 40), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    d.text((gap, 26), f"{number} · {title}", font=C.font(C.ROUNDED, 62, "Heavy"), fill=(0, 0, 0))
    d.text((gap, 100), blurb, font=C.font(C.ROUNDED, 26, "Medium"), fill=(90, 90, 100))
    for n, shot in enumerate(shots):
        t, m = rounded(shot, sw, sh, 28)
        sheet.paste(t, (gap + n * (sw + gap), 150), m)
    y = 150 + sh + gap
    t, m = rounded(hero_img, hw, hh, 28)
    sheet.paste(t, (gap, y), m)
    iw = width - hw - 3 * gap
    t, m = rounded(icon_img, iw, hh, 28)
    sheet.paste(t, (2 * gap + hw, y), m)
    return sheet


def short(doc):
    words = " ".join(doc.split())
    return words if len(words) < 190 else words[:words.rfind(" ", 0, 186)] + "…"


def render(raw, marketing, keys=None):
    out = marketing / "Concepts" / "Worlds"
    out.mkdir(parents=True, exist_ok=True)
    site = marketing.parent / "Website" / "assets"
    F.forest_eyes = lambda *a, **k: None
    for number, (key, title, make, colors) in enumerate(WORLDS, 1):
        if keys and key not in keys:
            continue
        canvas = make(W * N, H, 1.0, W)
        shots = with_type(colors, lambda: F.final_set(raw, marketing, canvas=canvas))
        folder = out / key
        folder.mkdir(exist_ok=True)
        for n, shot in enumerate(shots, 1):
            shot.save(folder / f"{n:02d}.png")
        hero_img = hero(make, colors, raw, site)
        hero_img.convert("RGB").save(folder / "website.png")
        board(title, short(make.__doc__), shots, hero_img, icon_tile(make, site), number).save(out / f"{key}.png")
        print("rendered", key, flush=True)
    overview(out)


def overview(out, h=560, gap=14):
    rows = [(n, t, k) for n, (k, t, _, _) in enumerate(WORLDS, 1) if (out / k / "01.png").exists()]
    w = round(W * h / H)
    hw = round(HERO[0] * h / HERO[1])
    cell = 3 * (w + gap) + hw + 40
    sheet = Image.new("RGB", (2 * cell + 40, math.ceil(len(rows) / 2) * (h + 80) + 20), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for r, (number, title, key) in enumerate(rows):
        ox, oy = 30 + (r % 2) * cell, 20 + (r // 2) * (h + 80)
        d.text((ox, oy), f"{number} · {title}", font=C.font(C.ROUNDED, 36, "Heavy"), fill=(0, 0, 0))
        for n in range(3):
            t, m = rounded(Image.open(out / key / f"0{n + 1}.png"), w, h, 18)
            sheet.paste(t, (ox + n * (w + gap), oy + 52), m)
        t, m = rounded(Image.open(out / key / "website.png"), hw, h, 18)
        sheet.paste(t, (ox + 3 * (w + gap), oy + 52), m)
    sheet.save(out / "overview.png")


if __name__ == "__main__":
    render(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:] or None)
