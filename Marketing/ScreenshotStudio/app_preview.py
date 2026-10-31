"""The App Store app preview: under 30 seconds of the real app, filmed by Scripts/record_preview.sh, in the header's night
forest with one short line per scene, at Apple's preview spec (886 x 1920, 30 fps, H.264, silent stereo AAC).

Run: python3 Marketing/ScreenshotStudio/app_preview.py Marketing/ScreenshotStudio/Raw Marketing/AppStore/AppPreview /tmp/cap
"""

import glob
import math
import shutil
import subprocess
import sys
import tempfile
from multiprocessing import Pool
from pathlib import Path

from PIL import Image, ImageDraw

import compose as c

W, H = 886, 1920
FPS = 30
HERE = Path(__file__).resolve().parent
SCREEN_W, SCREEN_TOP = 730, 318
SLIDE = 0.4
# Scene, headline, seconds on screen (the footage is sped up slightly to fit), and Dippy's pose.
SCENES = [
    ("home", "Your whole portfolio,\n*at a glance.*", 3.1, "wave"),
    ("zone", "Drag to where\nyou'd *buy.*", 4.3, "look-down"),
    ("smart", "*28* alerts,\nin plain words.", 3.3, "blush"),
    ("odds", "See your *odds*\nfirst.", 3.6, "look-left"),
    ("alert", "Get alerted the\n*moment it dips.*", 3.0, "wings"),
    ("flock", "See what the\n*flock* is doing.", 3.3, "wink"),
    ("widgets", "Right on your\n*Home Screen.*", 2.5, "look-down"),
]
INTRO, OUTRO = 2.5, 3.0
LENGTH = INTRO + sum(s[2] for s in SCENES) + OUTRO


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * x * (x * (x * 6 - 15) + 10)


class Film:
    def __init__(self, raw_dir, clips):
        self.raw_dir, raw = raw_dir, c.Raw(raw_dir)
        self.background = c.ForestStory((W, H), 1, 1000).canvas
        self.titles = {}
        for name, text, _, _ in SCENES:
            layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            c.title(layer, 0, W, text, 92, 86)
            self.titles[name] = layer
        self.frames = {name: sorted(glob.glob(f"{clips}/f-{name}/*.png")) for name, *_ in SCENES}
        self.mask = c.rounded_mask((SCREEN_W, round(SCREEN_W * 2868 / 1320)), 66)
        self.lock = c.localized_lock_screen(raw, raw_dir, "en")
        self.card = c.lock_alert_card(raw_dir, "en", width=round(SCREEN_W * 1.02), logical=330, body=c.SEARCH_ALERT["en"])
        self.widgets = c.fill_black_bottom(raw("iphone-home-widgets"))
        # The opening and the ending.
        self.hero = c.owl_image(raw_dir, "idle", 700)
        self.sleepy = {"idle": self.hero, "sleep": c.owl_image(raw_dir, "sleep", 700), "wink": c.owl_image(raw_dir, "wink", 700)}
        self.intro_text = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        c.title(self.intro_text, 0, W, "Meet *Dippy.*", 300, 124)
        self.outro_text = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        c.title(self.outro_text, 0, W, "He watches.\n*You relax.*", 240, 112)
        c.promises(self.outro_text, W / 2, 530, ["No login", "No ads", "Any broker"], unit=0.6)

    def screen(self, name, local, seconds):
        size = self.mask.size
        if name == "alert":
            image = self.lock.resize(size, Image.LANCZOS).convert("RGBA")
            drop = smooth((local - 0.35) / 0.55)
            if drop > 0:
                card = self.card.resize((round(self.card.width * size[0] / SCREEN_W * 0.94), round(self.card.height * 0.94)), Image.LANCZOS)
                y = -card.height + (round(size[1] * 0.27) + card.height) * drop
                faded = card.copy()
                faded.putalpha(card.getchannel("A").point(lambda a: round(a * min(1, drop * 1.5))))
                c.paste_clipped(image, faded, (size[0] - card.width) // 2, round(y))
            return image
        if name == "widgets":
            zoom = 1.0 + 0.035 * local / seconds
            w, h = round(self.widgets.width / zoom), round(self.widgets.height / zoom)
            x, y = (self.widgets.width - w) // 2, (self.widgets.height - h) // 3
            return self.widgets.crop((x, y, x + w, y + h)).resize(size, Image.LANCZOS).convert("RGBA")
        frames = self.frames[name]
        index = min(len(frames) - 1, round(local / seconds * (len(frames) - 1)))
        return Image.open(frames[index]).convert("RGBA").resize(size, Image.LANCZOS)

    def scene_layer(self, canvas, name, pose, local, seconds, dx, alpha):
        title = self.titles[name]
        if alpha < 1:
            title = title.copy()
            title.putalpha(title.getchannel("A").point(lambda a: round(a * alpha)))
        canvas.alpha_composite(title)
        image = self.screen(name, local, seconds)
        image.putalpha(self.mask)
        x = round((W - SCREEN_W) / 2 + dx)
        c.shadowed(canvas, image, x, SCREEN_TOP, blur=26, offset=14, opacity=150)

    def hero_layer(self, canvas, pose, rise, text, alpha):
        owl = self.sleepy[pose]
        top = round(H - owl.height * 0.86 * rise)
        c.paste_clipped(canvas, owl, (W - owl.width) // 2, top)
        layer = text.copy()
        layer.putalpha(text.getchannel("A").point(lambda a: round(a * alpha)))
        canvas.alpha_composite(layer)

    def frame(self, index):
        t = index / FPS
        canvas = self.background.copy()
        end_scenes = INTRO + sum(s[2] for s in SCENES)
        if t < INTRO:
            pose = "sleep" if 1.55 < t < 1.68 else "idle"
            leaving = smooth((t - (INTRO - SLIDE)) / SLIDE)
            self.hero_layer(canvas, pose, smooth(t / 0.9) * (1 - leaving), self.intro_text, smooth((t - 0.3) / 0.5) * (1 - leaving))
        if t >= end_scenes - SLIDE:
            local = t - end_scenes + SLIDE
            pose = "wink" if 1.6 < local < 2.0 else "idle"
            self.hero_layer(canvas, pose, smooth(local / 0.9), self.outro_text, smooth((local - 0.2) / 0.5))
        start = INTRO - SLIDE
        previous_end = start
        for position, (name, _, seconds, pose) in enumerate(SCENES):
            scene_start = INTRO if position else INTRO
            scene_start = INTRO + sum(s[2] for s in SCENES[:position])
            scene_end = scene_start + seconds
            if scene_start - SLIDE <= t < scene_end:
                enter = smooth((t - (scene_start - SLIDE)) / SLIDE)
                leave = smooth((t - (scene_end - SLIDE)) / SLIDE)
                dx = (1 - enter) * W - leave * W
                self.scene_layer(canvas, name, pose, max(0, t - scene_start), seconds, dx, enter * (1 - leave))
        return canvas.convert("RGB")


_film = None


def _init(raw_dir, clips):
    global _film
    _film = Film(raw_dir, clips)


def _render(job):
    index, folder = job
    _film.frame(index).save(folder / f"{index:04d}.png", compress_level=1)


def main(raw_dir, out_dir, clips):
    out_dir.mkdir(parents=True, exist_ok=True)
    frames = Path(tempfile.mkdtemp(prefix="dipwise-preview-"))
    total = round(LENGTH * FPS)
    with Pool(initializer=_init, initargs=(raw_dir, clips)) as pool:
        for _ in pool.imap_unordered(_render, [(i, frames) for i in range(total)], chunksize=8):
            pass
    encoder = Path(tempfile.gettempdir()) / "dipwise-encode-frames"
    subprocess.run(["swiftc", "-O", str(HERE / "encode_frames.swift"), "-o", str(encoder)], check=True, stderr=subprocess.DEVNULL)
    target = out_dir / "en" / "dipwise-preview-886x1920.mov"
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([str(encoder), str(frames), str(target), str(FPS), "preview"], check=True)
    # The poster: Dippy fully risen under his name.
    shutil.copy(frames / f"{round(1.3 * FPS):04d}.png", target.with_name("poster-886x1920.png"))
    shutil.rmtree(frames)
    print(LENGTH, "seconds")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3])
