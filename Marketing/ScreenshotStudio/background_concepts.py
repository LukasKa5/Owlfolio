"""Background concepts for the App Store set: the same images 1 to 6 (same headlines, phones, cards, Dippy and pills)
drawn over eleven different worlds, each built from the icon (white feathers, amber eyes, navy ink, orange beak) and
the header video (Dippy's forest, the sun-driven sky). Every sun in them obeys sky.py: orange only around a low sun.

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
import sky as S
import store_final as F

W, H, N = F.W, F.H, 9
TW = W * N
NAVY = (10, 27, 46)
AMBER = (250, 178, 40)
BEAK = (250, 150, 40)
FEATHER = (228, 236, 244)
FEATHER_SHADE = (190, 206, 222)
MINT = (47, 230, 160)
GREEN = (6, 125, 85)


def to_image(rgb):
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def gradient(stops, width=TW, height=H):
    return np.repeat(S.column(height, stops)[:, None, :], width, axis=1)


def trees(height, dark, light, seed_shift=0):
    """Dippy's forest along the whole set, recolored from `dark` (nearest firs) to `light` (furthest)."""
    land = C.forest((TW + seed_shift, height), -10 ** 9, moon=False, drop=0.1, sky=False).crop((seed_shift, 0, TW + seed_shift, height))
    rgb = np.asarray(land.convert("RGB"), dtype=np.float32)
    lum = rgb.mean(axis=2)
    alpha = np.asarray(land.getchannel("A"))
    lo, hi = np.percentile(lum[alpha > 128], 2), np.percentile(lum[alpha > 128], 98)
    t = np.clip((lum - lo) / max(1, hi - lo), 0, 1)[..., None]
    out = np.array(dark, dtype=np.float32) * (1 - t) + np.array(light, dtype=np.float32) * t
    image = to_image(out)
    image.putalpha(land.getchannel("A"))
    return image


def stars(canvas, count, top=0.0, bottom=0.55, seed=7, level=1.0):
    rng = random.Random(seed)
    d = ImageDraw.Draw(canvas)
    for _ in range(count):
        x, y = rng.uniform(0, TW), rng.uniform(H * top, H * bottom)
        r = rng.choice([2.2, 3.0, 4.2])
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, round(rng.randint(70, 190) * level)))


def disc(canvas, x, y, r, color, glow=None, glow_reach=3.0, glow_alpha=110):
    if glow:
        layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).ellipse((x - r * glow_reach, y - r * glow_reach, x + r * glow_reach, y + r * glow_reach), fill=glow + (glow_alpha,))
        canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(r * 1.1)))
    C.aa_shapes(canvas, lambda dr, k: dr.ellipse(((x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k), fill=255), color)


def settle(canvas, height, color, strength=235):
    """The lowest forest fades into shadow so phones and pills stand out."""
    ramp = np.linspace(0, 1, height) ** 1.6 * strength
    shade = Image.new("RGBA", (TW, height), color + (0,))
    shade.putalpha(Image.fromarray(np.repeat(ramp[:, None], TW, axis=1).astype(np.uint8), "L"))
    canvas.alpha_composite(shade, (0, H - height))


# --- 1 · One Long Sunset --------------------------------------------------------------------------------------

def one_long_sunset():
    """The whole set is a single panorama of one sunset: the sun sits on the treeline between images 3 and 4, its
    amber glow (Dippy's eye color) spreading across every image and cooling to rose and navy at the ends."""
    treeline = H - 820
    rgb = S.paint(TW, H, 0.03, W * 3 - 33, treeline, reach=W * 6.5)
    canvas = to_image(rgb)
    stars(canvas, 120, 0, 0.3, level=0.35)
    C.sun_disc(canvas, W * 3 - 33, treeline - 40, 120, 0.03)
    canvas.alpha_composite(trees(1500, (22, 16, 34), (92, 56, 82)), (0, H - 1500))
    settle(canvas, 900, (14, 10, 24))
    return canvas


# --- 2 · Aurora -----------------------------------------------------------------------------------------------

def aurora():
    """A clear winter night over the forest, with northern lights in the app's mint rippling across the whole set."""
    rgb = gradient([(0, (6, 16, 32)), (0.5, (12, 36, 60)), (0.75, (16, 52, 72)), (1, (8, 20, 34))])
    xs = np.arange(TW, dtype=np.float32)
    ys = np.arange(H, dtype=np.float32)[:, None]
    for k, (amp, base, phase, color, alpha) in enumerate([
            (220, 0.40, 0.0, (47, 230, 160), 0.6), (180, 0.33, 1.7, (80, 210, 220), 0.35), (160, 0.47, 3.1, (150, 120, 230), 0.2)]):
        center = H * base + amp * np.sin(xs / 900 + phase) + 120 * np.sin(xs / 310 + phase * 2)
        # A curtain: bright at its lower edge, fading upward, with fine vertical rays.
        below = (ys - center[None, :]) / 60
        above = (center[None, :] - ys) / 700
        band = np.where(ys > center[None, :], np.exp(-below ** 2), np.exp(-above ** 2 * 2.2))
        rays = 0.8 + 0.2 * np.sin(xs / 23 + np.sin(xs / 140) * 3)[None, :]
        a = np.clip(band * rays * alpha, 0, 1)[..., None]
        rgb = rgb * (1 - a) + np.array(color, dtype=np.float32) * a
    canvas = to_image(rgb)
    stars(canvas, 420, 0, 0.6, seed=3)
    canvas.alpha_composite(trees(1500, (4, 12, 22), (22, 52, 62)), (0, H - 1500))
    settle(canvas, 900, (4, 10, 20))
    return canvas


# --- 3 · First Snow (light) -----------------------------------------------------------------------------------

def first_snow():
    """A bright winter morning in the icon's own feather colors: pale blue-white sky, snowy firs in its grey-blues,
    a low white-gold sun with only a faint warmth (it's well up), navy headlines. The only light set in a dark store."""
    rgb = gradient([(0, (214, 228, 242)), (0.5, (232, 240, 248)), (0.8, (244, 247, 251)), (1, (236, 242, 248))])
    canvas = to_image(rgb)
    disc(canvas, W * 0.18, 1180, 90, (255, 252, 240), glow=(255, 226, 170), glow_reach=4, glow_alpha=120)
    back = trees(1500, (150, 172, 198), (214, 226, 238), seed_shift=400)
    canvas.alpha_composite(back, (0, H - 1600))
    front = trees(1500, (120, 144, 172), (196, 212, 230))
    canvas.alpha_composite(front, (0, H - 1400))
    # Snow on the ground.
    snow = gradient([(0, (236, 242, 248)), (1, (250, 252, 254))], height=420)
    snow_layer = to_image(snow)
    mask = Image.new("L", (TW, 420), 0)
    md = ImageDraw.Draw(mask)
    md.polygon([(0, 140)] + [(x, 120 + 40 * math.sin(x / 700)) for x in range(0, TW + 200, 200)] + [(TW, 420), (0, 420)], fill=255)
    snow_layer.putalpha(mask.filter(ImageFilter.GaussianBlur(6)))
    canvas.alpha_composite(snow_layer, (0, H - 420))
    rng = random.Random(4)
    d = ImageDraw.Draw(canvas)
    for _ in range(700):
        x, y, r = rng.uniform(0, TW), rng.uniform(0, H), rng.choice([3, 4, 5, 7])
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, rng.randint(140, 230)))
    return canvas


# --- 4 · Owl's Eyes -------------------------------------------------------------------------------------------

def owls_eyes():
    """Bold and graphic: the icon's navy ink, and Dippy's amber eyes as huge rings that span the store's gaps two
    images at a time, so a swipe reveals a pair of eyes watching. The sun of this world is his eye."""
    rgb = gradient([(0, (12, 30, 52)), (1, (8, 20, 36))])
    canvas = to_image(rgb)
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # A pair of eyes across each store gap: one at the right edge of an image, its twin at the left of the next.
    for pair, cy in ((0, 2150), (2, 2050), (4, 2200), (6, 2100), (8, 2150)):
        for cx in (W * pair + W - 150, W * pair + W + 216):
            if cx > TW + 1200:
                continue
            for r, color in ((640, (255, 255, 255, 40)), (590, AMBER + (210,)), (470, (238, 150, 30, 230)), (330, NAVY + (255,)),
                             (110, (255, 255, 255, 230))):
                d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color)
    canvas.alpha_composite(layer)
    stars(canvas, 160, 0, 0.45, seed=9, level=0.6)
    return canvas


# --- 5 · Buy-the-Dip Horizon ----------------------------------------------------------------------------------

def dip_horizon():
    """The hills behind the forest are a price line running through the whole set: it falls into a valley, a mint
    buy zone glows there, and the sun rises right out of the dip. The app's whole idea, as a landscape."""
    treeline = H - 900
    rgb = S.paint(TW, H, 0.06, W * 4.5, treeline, reach=W * 5)
    canvas = to_image(rgb)
    xs = np.arange(0, TW + 40, 40)
    # Highest at both ends of the set, falling into one deep dip in the middle, with small daily wiggles.
    line = [(x, treeline - 560 + 480 * math.exp(-((x - W * 4.5) / (W * 1.4)) ** 2) - 50 * math.sin(x / 260) * math.cos(x / 910)) for x in xs]
    zone = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    zd = ImageDraw.Draw(zone)
    zone_top = max(y for _, y in line) - 170
    zd.rectangle((0, zone_top - 40, TW, zone_top + 220), fill=MINT + (34,))
    zd.line([(0, zone_top - 40), (TW, zone_top - 40)], fill=MINT + (120,), width=4)
    zd.line([(0, zone_top + 220), (TW, zone_top + 220)], fill=MINT + (120,), width=4)
    canvas.alpha_composite(zone)
    C.sun_disc(canvas, W * 4.5, zone_top + 60, 110, 0.06)
    hills = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    hd = ImageDraw.Draw(hills)
    hd.polygon(line + [(TW, H), (0, H)], fill=(40, 34, 70, 255))
    hd.line(line, fill=(255, 210, 160, 200), width=8)
    canvas.alpha_composite(hills)
    canvas.alpha_composite(trees(1300, (14, 14, 30), (60, 46, 84)), (0, H - 1300))
    settle(canvas, 900, (10, 10, 22))
    return canvas


# --- 6 · Feathers (light) -------------------------------------------------------------------------------------

def feathers():
    """Minimal and soft, from the icon itself: white at the top, rows of Dippy's breast feathers (the icon's little
    chevrons) and his scalloped plumage in its pale grey-blues along the bottom, amber only in the headlines' pills."""
    rgb = gradient([(0, (248, 250, 252)), (0.6, (238, 243, 248)), (1, (222, 231, 240))])
    canvas = to_image(rgb)
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for row in range(7):
        y = H - 1250 + row * 190
        r = 150
        shade = tuple(round(a + (b - a) * row / 6) for a, b in zip(FEATHER, FEATHER_SHADE))
        off = (row % 2) * r
        for x in range(-r, TW + r, r * 2):
            d.ellipse((x + off - r, y - r, x + off + r, y + r), fill=shade + (255,))
            d.arc((x + off - r, y - r, x + off + r, y + r), 20, 160, fill=(255, 255, 255, 160), width=6)
    canvas.alpha_composite(layer)
    d = ImageDraw.Draw(canvas)
    rng = random.Random(2)
    for _ in range(80):
        x, y = rng.uniform(0, TW), rng.uniform(H - 1150, H - 100)
        s = 26
        d.line([(x - s, y - s * 0.6), (x, y), (x + s, y - s * 0.6)], fill=(150, 172, 198, 200), width=9, joint="curve")
    return canvas


# --- 7 · Moon Phases ------------------------------------------------------------------------------------------

def moon_phases():
    """Night all the way, deep navy over a low forest; the moon waxes image by image, from a thin crescent to full on
    the last, so swiping through the set feels like time passing while Dippy keeps watch."""
    rgb = gradient([(0, (8, 18, 36)), (0.55, (16, 40, 66)), (0.8, (22, 56, 82)), (1, (8, 20, 34))])
    canvas = to_image(rgb)
    stars(canvas, 500, 0, 0.62, seed=12)
    spots = [(250, 1260), (1080, 1200), (230, 1240), (1100, 1180), (230, 1240), (1100, 1300), (230, 1180), (1100, 1180), (660, 1180)]
    for i, (x, y) in enumerate(spots):
        cx, r = W * i + x, 84
        phase = (i + 1) / N
        disc(canvas, cx, y, r, (255, 244, 214), glow=(255, 236, 190), glow_reach=2.6, glow_alpha=round(40 + 90 * phase))
        if phase < 1:
            # The shadowed part, the sky's color, sliding off as the moon waxes.
            shift = r * 2 * phase
            sky_px = tuple(int(v) for v in rgb[y, cx])
            C.aa_shapes(canvas, lambda dr, k, cx=cx, y=y, shift=shift: dr.ellipse(((cx - r - shift) * k, (y - r) * k, (cx + r - shift) * k, (y + r) * k), fill=255), sky_px)
    canvas.alpha_composite(trees(1300, (4, 12, 22), (24, 48, 70)), (0, H - 1300))
    settle(canvas, 800, (4, 10, 20))
    return canvas


# --- 8 · Paper Forest -----------------------------------------------------------------------------------------

def paper_forest():
    """Dawn as a paper-cut diorama: five layers of hills and firs with soft shadows between them, from peach near the
    rising sun to deep teal in front, so the phones seem to stand inside a little handmade world."""
    treeline = H - 1150
    rgb = S.paint(TW, H, 0.12, W * 0.4, treeline, reach=W * 4)
    canvas = to_image(rgb)
    C.sun_disc(canvas, W * 0.4, treeline - 150, 120, 0.12)
    colors = [(238, 168, 150), (186, 132, 150), (110, 104, 140), (44, 78, 110), (14, 40, 60)]
    for k, color in enumerate(colors):
        base = H - 1300 + k * 210
        rng = random.Random(k + 30)
        layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        pts = [(x, base + 70 * math.sin(x / (600 + k * 90) + k) + 40 * math.sin(x / 230 + k * 2)) for x in range(0, TW + 60, 60)]
        d.polygon(pts + [(TW, H), (0, H)], fill=color + (255,))
        for _ in range(int(TW / 260) if k >= 2 else 0):
            x = rng.uniform(0, TW)
            h = rng.uniform(160, 340) * (0.7 + k * 0.12)
            y0 = base + 70 * math.sin(x / (600 + k * 90) + k) + 20
            w = h * 0.36
            d.polygon([(x, y0 - h), (x - w, y0), (x + w, y0)], fill=color + (255,))
        shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        shadow.putalpha(layer.getchannel("A").point(lambda a: round(a * 0.35)))
        canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(26)), (0, -14))
        canvas.alpha_composite(layer)
    return canvas


# --- 9 · Amber & Ink ------------------------------------------------------------------------------------------

def amber_ink():
    """A poster set: flat navy ink, one huge amber sun half-set on a flat ink horizon in every image (alternating
    sides, so each pair frames the store's gap), with fine rays. No forest, no gradients; just the icon's two colors."""
    canvas = Image.new("RGBA", (TW, H), (14, 32, 56, 255))
    horizon = H - 720
    for i in range(N):
        cx = W * i + (W * 0.15 if i % 2 == 0 else W * 0.85)
        layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for r, a in ((1050, 26), (880, 40), (700, 255)):
            d.ellipse((cx - r, horizon - r, cx + r, horizon + r), fill=AMBER + (a,))
        for k in range(18):
            ang = math.pi + math.pi * k / 17
            d.line([(cx + 760 * math.cos(ang), horizon + 760 * math.sin(ang)), (cx + 1300 * math.cos(ang), horizon + 1300 * math.sin(ang))],
                   fill=AMBER + (60,), width=10)
        canvas.alpha_composite(layer)
    ImageDraw.Draw(canvas).rectangle((0, horizon, TW, H), fill=(8, 20, 36, 255))
    return canvas


# --- 10 · Constellations --------------------------------------------------------------------------------------

def constellations():
    """A deep, starry sky where the brightest stars are joined into a price line that crosses the whole set, dipping
    into a buy zone of tiny mint stars, and Dippy's own face drawn as a constellation over image 9's place."""
    rgb = gradient([(0, (6, 12, 28)), (0.6, (14, 30, 56)), (1, (10, 22, 40))])
    canvas = to_image(rgb)
    stars(canvas, 900, 0, 0.75, seed=21, level=0.8)
    pts = []
    rng = random.Random(8)
    for k in range(0, 46):
        x = k * TW / 45
        y = 1250 + 260 * math.sin(x / 1900) + 200 * math.exp(-((x - W * 3.5) / 900) ** 2) + rng.uniform(-90, 90)
        pts.append((x, y))
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.line(pts, fill=(200, 230, 255, 160), width=6)
    for x, y in pts:
        d.ellipse((x - 9, y - 9, x + 9, y + 9), fill=(255, 255, 255, 255))
        d.ellipse((x - 22, y - 22, x + 22, y + 22), fill=(255, 255, 255, 30))
    for _ in range(140):
        x, y = rng.uniform(W * 2.8, W * 4.2), rng.uniform(1500, 1720)
        d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=MINT + (220,))
    canvas.alpha_composite(layer)
    canvas.alpha_composite(trees(1000, (2, 8, 18), (16, 30, 48)), (0, H - 1000))
    settle(canvas, 700, (2, 6, 14))
    return canvas


# --- 11 · Morning Mist ----------------------------------------------------------------------------------------

def morning_mist():
    """The header's day forest seen through fog: four rows of firs fading into a pale mint-teal haze, the sun a soft
    white disc, high enough that there's no orange. Calm, airy, and still unmistakably Dippy's forest."""
    rgb = gradient([(0, (18, 72, 96)), (0.3, (40, 112, 130)), (0.6, (120, 190, 190)), (0.8, (190, 226, 216)), (1, (170, 214, 204))])
    canvas = to_image(rgb)
    disc(canvas, W * 1.12, 1000, 110, (255, 253, 240), glow=(255, 250, 225), glow_reach=4, glow_alpha=150)
    for k, (fh, dark, light, haze) in enumerate([
            (1700, (110, 170, 172), (150, 198, 196), 0.0), (1550, (70, 138, 146), (110, 170, 172), 0.0),
            (1400, (34, 98, 110), (70, 140, 148), 0.0), (1250, (10, 54, 66), (30, 90, 100), 0.0)]):
        canvas.alpha_composite(trees(fh, dark, light, seed_shift=500 * k), (0, H - fh + 60 * k))
        fog = Image.new("RGBA", (TW, 500), (210, 236, 228, 0))
        fog.putalpha(Image.fromarray(np.repeat((np.sin(np.linspace(0, np.pi, 500)) * 90)[:, None], TW, axis=1).astype(np.uint8), "L"))
        canvas.alpha_composite(fog, (0, H - fh + 60 * k + 300))
    settle(canvas, 700, (6, 36, 46), strength=220)
    return canvas


CONCEPTS = [
    ("01-one-long-sunset", "One Long Sunset", one_long_sunset, False),
    ("02-aurora", "Aurora", aurora, False),
    ("03-first-snow", "First Snow", first_snow, True),
    ("04-owls-eyes", "Owl's Eyes", owls_eyes, False),
    ("05-dip-horizon", "Buy-the-Dip Horizon", dip_horizon, False),
    ("06-feathers", "Feathers", feathers, True),
    ("07-moon-phases", "Moon Phases", moon_phases, False),
    ("08-paper-forest", "Paper Forest", paper_forest, False),
    ("09-amber-ink", "Amber & Ink", amber_ink, False),
    ("10-constellations", "Constellations", constellations, False),
    ("11-morning-mist", "Morning Mist", morning_mist, False),
]


def render(raw, marketing, names=None):
    out = marketing / "Concepts" / "Backgrounds"
    out.mkdir(parents=True, exist_ok=True)
    rows = []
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
        rows.append((title, shots))
        strip(shots, title).save(out / f"{key}.png")
        print("rendered", key, flush=True)
    if not names:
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
    sheet = Image.new("RGB", (2 * (6 * (w + gap) + 60), 6 * (h + 80) + 20), (242, 242, 247))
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
