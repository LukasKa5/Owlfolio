"""The day-and-night header video, in every language the app supports: one day and night in Dippy's forest, as a 20-second loop at App Store
Connect's header video spec (21:9, 3840 x 1646, 30 fps, .mov, no sound).

It follows the sky the way it really works, so every moment leads to the next and nothing ever jumps or stalls:
  - Looking south, as from Europe or North America: the sun rises behind the firs on the left (east) and sets behind
    those on the right (west), on one arc at
    an even pace. The sky follows it: day in the icon's teal, a long dusk from the sun nearing the trees until the
    moon is well up, the icon's navy night, and a long dawn around sunrise.
  - The stars come out with the dark and fade with the dawn.
  - The full moon rises as the sun sets, from behind the trees on the right, crosses the sky at an even pace, and
    sets behind the trees on the left, well before the sun comes up. There are no words: just the forest, the sky
    and Dippy.
  - Dippy follows the sun and the moon with his eyes, blinks, and winks at you. He never sleeps.
Every bit of motion is continuous, and Dippy's faces blend into each other.

Run:  python3 Marketing/ScreenshotStudio/header_daynight.py Marketing/ScreenshotStudio/Raw Marketing/AppStore/HeaderVideo
"""

import math
import random
import shutil
import subprocess
import sys
import tempfile
from multiprocessing import Pool
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as c
import numpy as np
import sky as S

SIZE = (3840, 1646)
FPS = 30
SUBFRAMES = 2                     # each frame blends two moments, a touch of motion blur, so 30 fps glides
SECONDS = 20
FRAMES = FPS * SECONDS
HERE = Path(__file__).resolve().parent

SUNRISE, DAYLIGHT = 17.0, 8.0     # the sun comes up at 17 s and is up for 8 s, across the loop's seam
MOONRISE, MOONSET = 5.2, 15.0     # a full moon rises as the sun sets, and sets well before sunrise
TRANSIT = (MOONRISE + MOONSET) / 2  # its highest point, in the "o"

TWILIGHT = 3.4                    # seconds from the sun touching the trees to full night (and from full night to dawn)

# The sky comes from the sun alone (sky.py, shared with every App Store image and the app's intro): its colors follow
# how high the sun is over the treeline, and the orange of sunset and sunrise glows around where the sun is.

# Dippy never sleeps: one blink, and his eyes on whatever is moving in the sky.
FACES = [
    ("sleep", 1.0, 1.16, 0.05),        # a blink
    ("look-right", 2.6, 5.0, 0.3),     # the sun going down in the west, on the right
    ("look-left", 5.6, 8.6, 0.3),      # the full moon rising in the east, on the left
    ("look-up", 8.6, 9.8, 0.3),        # the moon reaching the "o"
    ("wink", 10.4, 10.9, 0.1),         # a wink at you, the moon in its letter
    ("look-right", 12.4, 14.8, 0.3),   # the moon setting in the west, on the right
    ("look-left", 16.6, 19.0, 0.3),    # the sun coming up in the east, on the left
]


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * x * (x * (x * 6 - 15) + 10)


def between(t, start, end):
    return smooth((t - start) / (end - start))


def faces_at(t):
    weights = []
    for pose, start, end, fade in FACES:
        w = min(between(t, start - fade, start), 1 - between(t, end, end + fade))
        if w > 0.001:
            weights.append((pose, w))
    return weights


def sun_progress(t):
    """How far across its arc the sun is (0 rising, 1 setting), or None while it is down, and its height: positive
    above the horizon, negative below it, deepest at midnight."""
    since = (t - SUNRISE) % SECONDS
    if since < DAYLIGHT:
        p = since / DAYLIGHT
        return p, math.sin(math.pi * p)
    q = (since - DAYLIGHT) / (SECONDS - DAYLIGHT)
    return None, -math.sin(math.pi * q)


def moon_progress(t):
    """How far along its arc the moon is (0 rising, 1 setting): an even pace that slows to rest in the "o" at its
    highest point, then picks up again, symmetric, so it rises and sets at the same speed."""
    if not MOONRISE <= t <= MOONSET:
        return None

    def speed(x):
        # An even pace all the way across, like the real moon.
        return 1.0

    def travelled(x, steps=400):
        h = (x - MOONRISE) / steps
        return sum(speed(MOONRISE + (i + 0.5) * h) for i in range(steps)) * h

    return travelled(t) / travelled(MOONSET)


def recolor(layer, scale, offset):
    r, g, b, a = layer.split()
    channels = [ch.point(lambda v, s=s, o=o: min(255, round(v * s + o))) for ch, s, o in zip((r, g, b), scale, offset)]
    return Image.merge("RGBA", (*channels, a))


class Stage:
    def __init__(self, raw_dir, lang):
        W, H = SIZE
        u = self.u = H / 1080
        cx = W / 2

        lines = Image.new("RGBA", SIZE, (0, 0, 0, 0))
        ld = ImageDraw.Draw(lines)
        for i in range(1, 6):
            ld.line([(0, H * 0.12 * i), (W, H * 0.12 * i)], fill=(160, 210, 230, 16), width=max(1, round(2 * u)))
        self.lines = lines

        night = c.forest(SIZE, cx, moon=False, drop=0.1, front_gap=0.8, sky=False)
        self.land = {
            "night": night,
            "dusk": recolor(night, (1.25, 1.0, 1.05), (22, 6, 16)),
            "day": recolor(night, (1.3, 1.6, 1.3), (8, 26, 22)),
        }
        alpha = np.asarray(night.getchannel("A"))
        self.land_alpha = night.getchannel("A")
        self.treeline = int(np.argmax((alpha > 128).mean(axis=1) > 0.2))
        self.summit = H * 1.15 - H * 0.9
        self.land_rgb = {k: np.asarray(v.convert("RGB"), dtype=np.float32) for k, v in self.land.items()}
        top = int(np.argmax((alpha > 128).mean(axis=1) > 0.01))
        rows = np.arange(H, dtype=np.float32)
        self.land_fade = np.where(rows >= top, np.exp(-(rows - top) / (H * 0.18)), 0)[:, None]
        self.rise, self.set = self.treeline_times()
        shade = Image.new("L", (64, 36), 0)
        ImageDraw.Draw(shade).ellipse((-14, -10, 78, 46), fill=255)
        self.shade = shade.filter(ImageFilter.GaussianBlur(7)).resize(SIZE, Image.BICUBIC).point(lambda v: 255 - v)

        rng = random.Random(5)
        self.starfield = Image.new("RGBA", SIZE, (0, 0, 0, 0))
        sd = ImageDraw.Draw(self.starfield)
        for _ in range(int(W / H * 26)):
            sx, sy = rng.uniform(0, W), rng.uniform(H * 0.02, H * 0.5)
            r = rng.choice([1.6, 2.2, 3.0]) * u
            sd.ellipse((sx - r, sy - r, sx + r, sy + r), fill=(255, 255, 255, rng.randint(60, 170)))
        rng = random.Random(27)
        self.stars = []
        for _ in range(22):
            x, y = rng.uniform(0.04, 0.96) * W, rng.uniform(0.04, 0.34) * H
            r = rng.uniform(2.2, 3.4) * u
            # Whole twinkles per loop, so the last frame meets the first.
            self.stars.append((x, y, self.sparkle(r, rng.random() < 0.3), rng.choice([5, 6, 7]), rng.uniform(0, 2 * math.pi)))

        # The line with a real "o", in the same font and spacing as the rest, kept on its own layer.
        (text_size, max_width, middle), (ox, feet, height) = c.header_layout(SIZE)
        self.text = Image.new("RGBA", SIZE, (0, 0, 0, 0))
        letters = []
        self.slot = c.moonlit_line(self.text, c.TAGLINES[lang], cx, 0, lang, text_size, max_width, u, middle=middle,
                                   draw_moons=False, letters=letters, natural=True)[0]
        self.letter = Image.new("RGBA", SIZE, (0, 0, 0, 0))
        letter, lx, ltop, font, color = letters[0]
        ImageDraw.Draw(self.letter).text((lx, ltop), letter, font=font, fill=color)

        self.owls = {p: c.owl_image(raw_dir, p, height) for p in ("idle", "sleep", "look-left", "look-right", "look-up", "wink")}
        idle = self.owls["idle"]
        self.owl_at = (round(ox - idle.width / 2), round(feet - idle.height * 0.97))

        mx, my, mr = self.slot
        self.moon = self.body(mr * 1.2, moon=True)
        self.sun = self.body(H * 0.075, moon=False)

    def treeline_times(self):
        """When the sun's disc center crosses the treeline on the way up and on the way down."""
        crossings = []
        steps = 4000
        for k in range(steps):
            p0, p1 = k / steps, (k + 1) / steps
            y0, y1 = self.sun_at(p0)[1], self.sun_at(p1)[1]
            if (y0 - self.treeline) * (y1 - self.treeline) <= 0:
                crossings.append(SUNRISE + p0 * DAYLIGHT)
        return crossings[0] % SECONDS, crossings[-1] % SECONDS

    def sun_state(self, t):
        """The sun's altitude over the treeline (1 at its highest, 0 on the trees, -0.45 full night) and the x the
        sky's glow centers on: the sun itself while it's up, then where it went down or will come up."""
        sun, _ = sun_progress(t)
        if sun is not None:
            x, y = self.sun_at(sun)
            if y <= self.treeline:
                return (self.treeline - y) / (self.treeline - self.summit), x
        after_set = (t - self.set) % SECONDS
        before_rise = (self.rise - t) % SECONDS
        if after_set < before_rise:
            p = ((self.set - SUNRISE) % SECONDS) / DAYLIGHT
            return S.FULL_NIGHT * after_set / TWILIGHT, self.sun_at(p)[0]
        p = ((self.rise - SUNRISE) % SECONDS) / DAYLIGHT
        return S.FULL_NIGHT * before_rise / TWILIGHT, self.sun_at(p)[0]

    def sparkle(self, r, glint):
        size = round(r * (9 if glint else 4))
        image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        d = ImageDraw.Draw(image)
        m = size / 2
        d.ellipse((m - r * 1.8, m - r * 1.8, m + r * 1.8, m + r * 1.8), fill=(255, 255, 255, 40))
        if glint:
            d.polygon([(m, 0), (m + r * 0.35, m), (m, size), (m - r * 0.35, m)], fill=(255, 255, 255, 150))
            d.polygon([(0, m), (m, m - r * 0.35), (size, m), (m, m + r * 0.35)], fill=(255, 255, 255, 150))
        d.ellipse((m - r, m - r, m + r, m + r), fill=(255, 255, 255, 255))
        return image

    def body(self, r, moon):
        pad = round(r * 6)
        disc = Image.new("RGBA", (pad * 2, pad * 2), (0, 0, 0, 0))
        if moon:
            c.full_moon(disc, pad, pad, r)
            glow_color, reach = (255, 236, 190, 120), 2.6
        else:
            c.aa_shapes(disc, lambda d, k: d.ellipse(((pad - r) * k, (pad - r) * k, (pad + r) * k, (pad + r) * k), fill=255), (255, 248, 226))
            glow_color, reach = (255, 240, 200, 150), 4.0
        glow = Image.new("RGBA", disc.size, (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse((pad - r * reach, pad - r * reach, pad + r * reach, pad + r * reach), fill=glow_color)
        glow = glow.filter(ImageFilter.GaussianBlur(r * 1.2))
        warm = (1.0, 0.72, 0.46)
        return {"disc": disc, "glow": glow, "r": r, "warm": (recolor(disc, warm, (0, 0, 0)), recolor(glow, warm, (0, 0, 0)))}

    def place(self, canvas, body, x, y, r, warmth=0.0, glow=1.0):
        k = r / body["r"]
        size = (max(2, round(body["disc"].width * k)), max(2, round(body["disc"].height * k)))
        at = (round(x - size[0] / 2), round(y - size[1] / 2))
        disc = Image.blend(body["disc"], body["warm"][0], warmth) if warmth > 0.01 else body["disc"]
        halo = Image.blend(body["glow"], body["warm"][1], warmth) if warmth > 0.01 else body["glow"]
        if glow > 0:
            halo = halo.resize(size, Image.BILINEAR)
            halo.putalpha(halo.getchannel("A").point(lambda a: min(255, round(a * glow))))
            canvas.alpha_composite(halo, at)
        canvas.alpha_composite(disc.resize(size, Image.LANCZOS), at)

    def sun_at(self, p):
        """The sun's arc: up from behind the trees on the right, high over the line, down behind the trees on the left."""
        W, H = SIZE
        angle = math.pi * p
        # High enough to pass over the line, low enough to stay below iPhone's and iPad's controls at the top.
        return W / 2 - H * 0.95 * math.cos(angle), H * 1.15 - H * 0.9 * math.sin(angle)

    def moon_at(self, p):
        """The moon's arc: up from behind the trees on the right, high over the forest, down behind the trees on the
        left, the same arc as the sun's."""
        W, H = SIZE
        angle = math.pi * p
        return W / 2 - H * 1.25 * math.cos(angle), H * 1.15 - H * 0.88 * math.sin(angle)

    def land_at(self, dark, altitude, glow_x):
        """The forest in its day, dusk and night tints, its treetops catching the glow on the sun's side."""
        L = self.land_rgb
        if dark <= 0.5:
            rgb = L["day"] * (1 - dark * 2) + L["dusk"] * dark * 2
        else:
            rgb = L["dusk"] * (2 - dark * 2) + L["night"] * (dark * 2 - 1)
        W = SIZE[0]
        warm = S.land_warmth(altitude) * np.exp(-((np.arange(W) - glow_x) / (W * 0.45)) ** 2)
        k = (self.land_fade * warm[None, :])[..., None]
        rgb = rgb * (1 - k) + S.GLOW_CORE * 0.75 * k
        image = Image.fromarray(rgb.clip(0, 255).astype(np.uint8), "RGB").convert("RGBA")
        image.putalpha(self.land_alpha)
        return image

    def mix(self, images, dark):
        if dark <= 0.5:
            return Image.blend(images["day"], images["dusk"], dark * 2)
        return Image.blend(images["dusk"], images["night"], (dark - 0.5) * 2)

    def frame(self, index):
        moments = [self.moment((index + k / SUBFRAMES) / FPS) for k in range(SUBFRAMES)]
        image = moments[0]
        for k, other in enumerate(moments[1:], start=2):
            image = Image.blend(image, other, 1 / k)
        return image

    def moment(self, t):
        sun, height = sun_progress(t)
        altitude, glow_x = self.sun_state(t)
        dark = S.darkness(altitude)
        W, H = SIZE
        canvas = Image.fromarray(S.paint(W, H, altitude, glow_x, self.treeline, reach=W * 0.7).clip(0, 255).astype(np.uint8), "RGB").convert("RGBA")
        canvas.alpha_composite(self.lines)

        stars = smooth((dark - 0.6) / 0.35)
        if stars > 0.001:
            field = self.starfield.copy()
            field.putalpha(self.starfield.getchannel("A").point(lambda a: round(a * stars)))
            canvas.alpha_composite(field)
            for x, y, sprite, cycles, offset in self.stars:
                level = stars * (0.3 + 0.7 * (0.5 + 0.5 * math.sin(2 * math.pi * cycles * t / SECONDS + offset)))
                faded = sprite.copy()
                faded.putalpha(sprite.getchannel("A").point(lambda a: round(a * level)))
                canvas.alpha_composite(faded, (round(x - sprite.width / 2), round(y - sprite.height / 2)))

        if sun is not None:
            sx, sy = self.sun_at(sun)
            c.sun_disc(canvas, sx, sy, self.sun["r"], altitude)

        moon = moon_progress(t)
        coverage = 0.0
        if moon is not None:
            mx, my = self.moon_at(moon)
            # A soft glow in the "o" as it settles there.
            glow = 1.0
            self.place(canvas, self.moon, mx, my, self.slot[2], glow=glow)
            distance = math.hypot(mx - self.slot[0], my - self.slot[1])
            coverage = 1 - smooth(distance / (self.slot[2] * 2.2))

        # The land, in front of the sun and the moon, so they rise and set behind the trees.
        canvas.alpha_composite(self.land_at(dark, altitude, glow_x))
        vignette = Image.new("RGBA", SIZE, (4, 10, 20, 0))
        vignette.putalpha(self.shade.point(lambda v: round(v * (0.25 + 0.25 * dark))))
        canvas.alpha_composite(vignette)

        owl = self.owls["idle"]
        for pose, weight in faces_at(t):
            owl = Image.blend(owl, self.owls[pose], weight)
        c.paste_clipped(canvas, owl, *self.owl_at)

        # The line, in front of the moon as it glides behind the words; its "o" gives way as the moon covers it.
        if False and coverage < 0.999:
            shown = self.letter.copy()
            shown.putalpha(self.letter.getchannel("A").point(lambda a: round(a * (1 - coverage))))
            canvas.alpha_composite(shown)
        if False and coverage > 0.001:
            # (No line any more: the moon simply crosses the sky.)
            front = Image.new("RGBA", SIZE, (0, 0, 0, 0))
            self.place(front, self.moon, *self.moon_at(moon), self.slot[2], glow=0)
            front.putalpha(front.getchannel("A").point(lambda a: round(a * coverage)))
            canvas.alpha_composite(front)
        return canvas.convert("RGB")


_stage = None


def _init(raw_dir, lang):
    global _stage
    _stage = Stage(raw_dir, lang)


def _render(job):
    index, folder = job
    _stage.frame(index).save(folder / f"{index:04d}.png", compress_level=1)
    return index


def render(raw_dir, lang, out_dir, encoder):
    frames = Path(tempfile.mkdtemp(prefix=f"dipwise-daynight-{lang}-"))
    with Pool(initializer=_init, initargs=(raw_dir, lang)) as pool:
        for _ in pool.imap_unordered(_render, [(i, frames) for i in range(FRAMES)], chunksize=8):
            pass
    target = out_dir / lang / "header-day-night-3840x1646.mov"
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([str(encoder), str(frames), str(target), str(FPS)], check=True)
    shutil.copy(frames / "0000.png", target.with_name("poster-day-night-3840x1646.png"))
    shutil.rmtree(frames)


def main(raw_dir, out_dir, langs):
    encoder = Path(tempfile.gettempdir()) / "dipwise-encode-frames"
    subprocess.run(["swiftc", "-O", str(HERE / "encode_frames.swift"), "-o", str(encoder)], check=True)
    # The video has no words now, so one render serves every language.
    render(raw_dir, "en", out_dir, encoder)
    for lang in langs:
        if lang == "en":
            continue
        (out_dir / lang).mkdir(parents=True, exist_ok=True)
        for name in ("header-day-night-3840x1646.mov", "poster-day-night-3840x1646.png"):
            shutil.copy(out_dir / "en" / name, out_dir / lang / name)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:] or c.LANGUAGES)
