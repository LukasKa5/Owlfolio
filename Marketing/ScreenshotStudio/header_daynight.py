"""The day-and-night header video: one day and night in Dippy's forest, as a 30-second loop at App Store Connect's
header video spec (21:9, 3840 x 1646, 30 fps, 28 s, H.264 .mov, no sound). It has no words, so one file serves every language.

It follows the sky the way it really works, so every moment leads to the next and nothing ever jumps or stalls:
  - Looking south, as from Europe or North America: the sun rises behind the firs on the left (east) and sets behind
    those on the right (west). Its height follows one smooth curve, like the real day, slowing as it nears the trees.
  - The sky comes from the sun alone (sky.py): teal by day, a warm glow around the sun as it gets low, orange and rose
    as it touches the trees, lingering on that side after it sets, then the icon's navy night.
  - The stars come out with the dark and fade with the dawn.
  - The full moon is always opposite the sun: it rises on the left as the sun sets on the right.
  - Dippy follows the sun and the moon with his eyes, blinks, and winks at you. He never sleeps.
Every bit of motion is continuous, and Dippy's faces blend into each other.

Run:  python3 Marketing/ScreenshotStudio/header_daynight.py Marketing/ScreenshotStudio/Raw Marketing/AppStore/HeaderVideo
(one video for every language: it has no words)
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
DAY = 30                          # the story's own clock: every time below is on this 30-unit day
SECONDS = 28                      # the file: 28 s, safely inside App Store Connect's 5-30 s for header videos
FRAMES = FPS * SECONDS
HERE = Path(__file__).resolve().parent

NOON = 3.5                        # the loop starts mid-morning; noon at 3.5 s, sunset at 11 s, midnight at 18.5 s, sunrise at 26 s
PEAK = 0.8                        # how high the sun stands at noon, in sky.py's altitude (0 on the treeline)

# The sky comes from the sun alone (sky.py, shared with every App Store image and the app's intro). The sun's height
# follows one smooth curve through the whole day, a cosine like the real one, so it eases toward the trees and the
# light turns golden, orange and blue gradually: about four seconds from day to sunset, four more to night.
# The full moon is always exactly opposite the sun: it rises in the east as the sun sets in the west.


def angle(t):
    """The day's angle: 0 at noon, ±pi at midnight."""
    return 2 * math.pi * (t - NOON) / DAY


def sun_altitude(t):
    return PEAK * math.cos(angle(t))


# Dippy never sleeps: one blink, and his eyes on whatever is moving in the sky.
FACES = [
    ("sleep", 1.2, 1.36, 0.05),        # a blink
    ("look-right", 8.5, 11.3, 0.18),    # the sun going down in the west, on the right
    ("look-left", 12.5, 15.5, 0.18),    # the full moon rising in the east, on the left
    ("look-up", 16.6, 19.0, 0.18),      # the moon high over the forest
    ("wink", 20.0, 20.5, 0.1),         # a wink at you
    ("look-right", 22.8, 25.0, 0.18),   # the moon setting in the west, on the right
    ("look-left", 26.2, 29.2, 0.18),    # the sun coming up in the east, on the left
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

        # The very forest of the website and the app's intro (the same art in its day, dusk and night colors), across
        # the whole width and standing on the bottom edge, so all three show one place.
        def website_forest(name):
            art = Image.open(HERE.parents[1] / "Website" / "assets" / f"forest-{name}.webp").convert("RGBA")
            art = art.resize((W, round(art.height * W / art.width)), Image.LANCZOS)
            # The art has little see-through gaps between its trees; on a video the sun's glow would shine through
            # them after sunset, so each column is filled solid below its first tree, in the forest's own deepest color.
            a = np.asarray(art)
            solid = a[..., 3] > 200
            base = tuple(int(v) for v in np.median(a[solid][:, :3], axis=0)) + (255,)
            tops = np.where(solid.any(axis=0), solid.argmax(axis=0), art.height)
            fill = np.zeros_like(a)
            rows = np.arange(art.height)[:, None]
            fill[rows >= tops[None, :] + 40] = base
            backed = Image.fromarray(fill, "RGBA")
            backed.alpha_composite(art)
            layer = Image.new("RGBA", SIZE, (0, 0, 0, 0))
            layer.alpha_composite(backed, (0, H - art.height))
            return layer
        self.land = {name: website_forest(name) for name in ("night", "dusk", "day")}
        night = self.land["night"]
        alpha = np.asarray(night.getchannel("A"))
        self.land_alpha = night.getchannel("A")
        # The horizon is where the distant hills really are at the spot the sun goes down (just left of the tall firs
        # on the right), so it sinks all the way into them instead of vanishing above them.
        self.span = 0.26
        tops = [int(np.argmax(alpha[:, x] > 128)) for x in range(round(W * 0.72), round(W * 0.8), 4)]
        self.treeline = int(np.median(tops))
        self.land_rgb = {k: np.asarray(v.convert("RGB"), dtype=np.float32) for k, v in self.land.items()}
        top = int(np.argmax((alpha > 128).mean(axis=1) > 0.01))
        rows = np.arange(H, dtype=np.float32)
        self.land_fade = np.where(rows >= top, np.exp(-(rows - top) / (H * 0.18)), 0)[:, None]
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

    def across(self, a):
        """Where a body on the day's arc is across the sky at angle `a` (0 at its highest). It moves sideways at one
        steady pace the whole time, like the real sun, so near the horizon it sinks at a slant and keeps drifting the
        same way as it sets, instead of stopping and dropping straight down. It rises out of the hills on the left and
        sets into them on the right, just inside the tall firs at the edges."""
        W = SIZE[0]
        a = (a + math.pi) % (2 * math.pi) - math.pi
        return W / 2 + W * self.span * a / (math.pi / 2)

    def height(self, altitude):
        """The y for an altitude: on the treeline at 0, high over the forest at the peak, below UI at the top."""
        H = SIZE[1]
        return self.treeline - altitude * (self.treeline - H * 0.2) / PEAK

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
        moments = [self.moment((index + k / SUBFRAMES) / FPS * DAY / SECONDS) for k in range(SUBFRAMES)]
        image = moments[0]
        for k, other in enumerate(moments[1:], start=2):
            image = Image.blend(image, other, 1 / k)
        return image

    def moment(self, t):
        W, H = SIZE
        altitude = sun_altitude(t)
        sun_x = self.across(angle(t))
        dark = S.darkness(altitude)
        canvas = Image.fromarray(S.paint(W, H, altitude, sun_x, self.treeline, reach=W * 0.7).clip(0, 255).astype(np.uint8), "RGB").convert("RGBA")
        canvas.alpha_composite(self.lines)

        stars = smooth((dark - 0.6) / 0.35)
        if stars > 0.001:
            field = self.starfield.copy()
            field.putalpha(self.starfield.getchannel("A").point(lambda a: round(a * stars)))
            canvas.alpha_composite(field)
            for x, y, sprite, cycles, offset in self.stars:
                level = stars * (0.3 + 0.7 * (0.5 + 0.5 * math.sin(2 * math.pi * cycles * t / DAY + offset)))
                faded = sprite.copy()
                faded.putalpha(sprite.getchannel("A").point(lambda a: round(a * level)))
                canvas.alpha_composite(faded, (round(x - sprite.width / 2), round(y - sprite.height / 2)))

        # Both bodies are drawn whenever they're near or above the trees; the forest in front hides them as they set.
        r = self.sun["r"]
        if self.height(altitude) < self.treeline + r * 3:
            c.sun_disc(canvas, sun_x, self.height(altitude), r, altitude)
        moon_altitude = -altitude
        if self.height(moon_altitude) < self.treeline + self.slot[2] * 3:
            self.place(canvas, self.moon, self.across(angle(t) + math.pi), self.height(moon_altitude), self.slot[2])

        # The land, in front of the sun and the moon, so they rise and set behind the trees.
        canvas.alpha_composite(self.land_at(dark, altitude, sun_x))
        vignette = Image.new("RGBA", SIZE, (4, 10, 20, 0))
        vignette.putalpha(self.shade.point(lambda v: round(v * (0.25 + 0.25 * dark))))
        canvas.alpha_composite(vignette)

        owl = self.owls["idle"]
        for pose, weight in faces_at(t):
            owl = Image.blend(owl, self.owls[pose], weight)
        c.paste_clipped(canvas, owl, *self.owl_at)
        return canvas.convert("RGB")


_stage = None


def _init(raw_dir, lang):
    global _stage
    _stage = Stage(raw_dir, lang)


def _render(job):
    index, folder = job
    _stage.frame(index).save(folder / f"{index:04d}.png", compress_level=1)
    return index


def render(raw_dir, out_dir, encoder):
    """The one header video: it has no words, so every language uses the same file."""
    frames = Path(tempfile.mkdtemp(prefix="dipwise-daynight-"))
    with Pool(initializer=_init, initargs=(raw_dir, "en")) as pool:
        for _ in pool.imap_unordered(_render, [(i, frames) for i in range(FRAMES)], chunksize=8):
            pass
    target = out_dir / "header-day-night-3840x1646.mov"
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([str(encoder), str(frames), str(target), str(FPS)], check=True)
    shutil.copy(frames / "0000.png", target.with_name("poster-day-night-3840x1646.png"))
    shutil.rmtree(frames)


def main(raw_dir, out_dir):
    encoder = Path(tempfile.gettempdir()) / "dipwise-encode-frames"
    subprocess.run(["swiftc", "-O", str(HERE / "encode_frames.swift"), "-o", str(encoder)], check=True)
    render(raw_dir, out_dir, encoder)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
