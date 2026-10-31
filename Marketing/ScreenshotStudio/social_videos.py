"""Vertical ads and organic posts for TikTok, Instagram Reels and YouTube Shorts: 1080 x 1920, 30 fps, no sound, so a
trending or licensed track can be added on upload. Everything important stays clear of the apps' own buttons at the
right and bottom. They use real footage filmed by Scripts/record_preview.sh.

Run: python3 Marketing/ScreenshotStudio/social_videos.py Marketing/ScreenshotStudio/Raw Marketing/Ads/Videos /tmp/cap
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

W, H = 1080, 1920
FPS = 30
HERE = Path(__file__).resolve().parent
RED = (255, 84, 90)
LINE_X = 90, 950


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * x * (x * (x * 6 - 15) + 10)


class Kit:
    def __init__(self, raw_dir, clips):
        self.raw_dir, self.raw = raw_dir, c.Raw(raw_dir)
        self.forest = c.ForestStory((W, H), 1, 1100).canvas
        self.dark = c.vertical_gradient((W, H), [(0, (3, 8, 16)), (1, (8, 20, 34))])
        self.clips = {name: sorted(glob.glob(f"{clips}/f-{name}/*.png")) for name in ("home", "zone", "odds", "widgets", "flock")}
        self.owls = {}
        self.texts = {}
        self.mask = c.rounded_mask((780, round(780 * 2868 / 1320)), 72)
        self.lock = c.localized_lock_screen(self.raw, raw_dir, "en")
        self.card = c.lock_alert_card(raw_dir, "en", width=930, logical=330, body=c.SEARCH_ALERT["en"])
        self.icon = c.app_icon_tile(Image.open(raw_dir / "app-icon.png"), 230)
        self.widgets = c.fill_black_bottom(self.raw("iphone-home-widgets"))

    def owl(self, pose, height):
        return self.owls.setdefault((pose, height), c.owl_image(self.raw_dir, pose, height))

    def text(self, canvas, text, top, size, t=1.0, fill=None):
        """Big bold lines that rise and fade in. *Stars* are mint."""
        key = (text, top, size, fill)
        if key not in self.texts:
            layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            draw = ImageDraw.Draw(layer)
            f = c.font(c.ROUNDED, size, "Bold")
            y = top
            for line in text.split("\n"):
                parts = line.split("*")
                width = sum(draw.textlength(p, font=f) for p in parts)
                while width > 900:
                    size *= 0.95
                    f = c.font(c.ROUNDED, size, "Bold")
                    width = sum(draw.textlength(p, font=f) for p in parts)
                x = (W - width) / 2
                for index, part in enumerate(parts):
                    draw.text((x, y), part, font=f, fill=(c.MINT if index % 2 else (fill or c.WHITE)))
                    x += draw.textlength(part, font=f)
                y += round(size * 1.14)
            self.texts[key] = layer
        k = smooth(t)
        if k <= 0:
            return
        layer = self.texts[key]
        if k < 1:
            layer = layer.copy()
            layer.putalpha(layer.getchannel("A").point(lambda a: round(a * k)))
        canvas.alpha_composite(layer, (0, round((1 - k) * 34)))

    def dippy(self, canvas, pose, height, rise=1.0, show=0.86, x=None):
        owl = self.owl(pose, height)
        left = (W - owl.width) // 2 if x is None else x
        c.paste_clipped(canvas, owl, left, round(H - owl.height * show * rise))

    def screen(self, canvas, image, top=420, dx=0):
        image = image.convert("RGBA").resize(self.mask.size, Image.LANCZOS)
        image.putalpha(self.mask)
        c.shadowed(canvas, image, (W - image.width) // 2 + dx, top, blur=30, offset=16, opacity=160)

    def clip(self, name, t):
        frames = self.clips[name]
        return Image.open(frames[min(len(frames) - 1, round(smooth(t) * 0.25 * (len(frames) - 1) + t * 0.75 * (len(frames) - 1)))])

    def lock_with_alert(self, t):
        image = self.lock.copy().convert("RGBA").resize((1320, 2868))
        drop = smooth(t)
        if drop > 0:
            card = self.card.resize((1230, round(self.card.height * 1230 / self.card.width)), Image.LANCZOS)
            y = -card.height + (800 + card.height) * drop
            c.paste_clipped(image, card, 45, round(y))
        return image

    def falling_chart(self, canvas, t):
        """A price climbing to a peak, then the drop, drawn left to right, in red."""
        points = [(40, 1160), (150, 1110), (250, 1130), (350, 1010), (450, 1040), (560, 880), (650, 790), (730, 720),
                  (790, 930), (850, 1090), (930, 1280), (1040, 1480)]
        curve = c.smooth_curve(points, samples=14)
        shown = curve[:max(2, round(len(curve) * smooth(t)))]
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw = ImageDraw.Draw(layer)
        draw.line(shown, fill=RED + (60,), width=46, joint="curve")
        draw.line(shown, fill=RED + (255,), width=13, joint="curve")
        ex, ey = shown[-1]
        draw.ellipse((ex - 20, ey - 20, ex + 20, ey + 20), fill=c.WHITE)
        canvas.alpha_composite(layer)

    def end_card(self, canvas, t, line):
        canvas.alpha_composite(self.forest)
        k = smooth(t * 2.5)
        if k > 0:
            icon = self.icon.copy()
            icon.putalpha(icon.getchannel("A").point(lambda a: round(a * k)))
            canvas.alpha_composite(icon, ((W - icon.width) // 2, 400))
        self.text(canvas, "Dipwise", 670, 124, t * 2.5)
        self.text(canvas, line, 840, 60, t * 2.5 - 0.3)
        self.text(canvas, "No login. No ads.\nOn the App Store.", 1040, 50, t * 2.5 - 0.6, fill=(190, 208, 222))
        self.dippy(canvas, "wink" if 0.45 < t < 0.6 else "idle", 620, smooth(t * 2), 0.62)
        self.text(canvas, "Not investment advice.", 1180, 32, t * 2.5 - 0.6, fill=(150, 174, 192))


def bought_the_top(kit, canvas, s):
    """The pain everyone knows, then Dippy."""
    if s < 2.8:
        canvas.alpha_composite(kit.dark)
        kit.falling_chart(canvas, s / 1.5)
        kit.text(canvas, "You bought the top.", 260, 96, s / 0.3)
        kit.text(canvas, "*Again.*", 390, 120, (s - 1.6) / 0.25, )
    elif s < 5.6:
        canvas.alpha_composite(kit.forest)
        l = s - 2.8
        pose = "sleep" if 1.5 < l < 1.63 else "idle"
        kit.dippy(canvas, pose, 900, smooth(l / 0.5))
        kit.text(canvas, "Hi. I'm Dippy.", 330, 104, (l - 0.3) / 0.35)
        kit.text(canvas, "Next time, tell me\nyour price first.", 480, 70, (l - 1.1) / 0.35)
    elif s < 10.1:
        canvas.alpha_composite(kit.forest)
        l = s - 5.6
        kit.text(canvas, "Drag where\nyou'd *really* buy.", 150, 88, l / 0.3)
        kit.screen(canvas, kit.clip("zone", l / 4.5))
    elif s < 12.8:
        canvas.alpha_composite(kit.forest)
        l = s - 10.1
        c.full_moon(canvas, 830, 330, 80)
        kit.dippy(canvas, "sleep", 900, smooth(l / 0.4))
        kit.text(canvas, "Now close the app.", 500, 88, (l - 0.1) / 0.3)
        kit.text(canvas, "Go live your life.", 620, 72, (l - 0.9) / 0.3)
    elif s < 16.2:
        canvas.alpha_composite(kit.forest)
        l = s - 12.8
        kit.text(canvas, "I'll tell you\nwhen it *dips*.", 150, 92, l / 0.3)
        kit.screen(canvas, kit.lock_with_alert((l - 0.5) / 0.5))
    else:
        kit.end_card(canvas, (s - 16.2) / 2.8, "Buy the dip with a plan.")


def day_412(kit, canvas, s):
    """A deadpan diary, written by the owl. Made to be a series."""
    canvas.alpha_composite(kit.forest)
    if s < 16.5:
        pose = "idle"
        if 2.1 < s < 2.24 or 9.1 < s < 9.24:
            pose = "sleep"
        if 4.6 < s < 7.0:
            pose = "look-left"
        if 13.6 < s < 14.4:
            pose = "wink"
        show = 0.86 if not 9.6 < s < 13.4 else 0
        if show:
            kit.dippy(canvas, pose, 900, smooth(s / 0.4))
    if s < 2.4:
        kit.text(canvas, "*Day 412*\nof watching your\nstocks for you.", 300, 92, s / 0.3)
    elif s < 4.6:
        kit.text(canvas, "You opened your\nbroker 47 times today.", 340, 76, (s - 2.4) / 0.25)
    elif s < 7.0:
        kit.text(canvas, "Nothing happened\n47 times.", 340, 86, (s - 4.6) / 0.25)
    elif s < 9.6:
        kit.text(canvas, "I'm an owl.\nI literally only do this.", 340, 76, (s - 7.0) / 0.25)
    elif s < 13.4:
        l = s - 9.6
        kit.text(canvas, "It's still *4.7%*\nfrom your buy zone.", 150, 84, l / 0.25)
        kit.screen(canvas, kit.widgets.resize((1320, 2868)))
    elif s < 16.5:
        kit.text(canvas, "Put the phone down.\n*I've got this.*", 340, 82, (s - 13.4) / 0.25)
    else:
        kit.end_card(canvas, (s - 16.5) / 2.8, "Your stock-watching owl.")


def three_am(kit, canvas, s):
    """The late-night refresh, and the odds, which are the thing no one else shows this simply."""
    if s < 3.4:
        canvas.alpha_composite(kit.dark)
        kit.text(canvas, "3:12 AM.", 330, 170, s / 0.3)
        kit.text(canvas, "You're refreshing\na stock chart.", 560, 84, (s - 1.0) / 0.3)
    elif s < 6.0:
        canvas.alpha_composite(kit.forest)
        l = s - 3.4
        c.full_moon(canvas, 830, 300, 80)
        pose = "sleep" if l < 1.4 else "wink"
        kit.dippy(canvas, pose, 900, smooth(l / 0.3))
        kit.text(canvas, "The market is closed.", 430, 76, l / 0.3)
        kit.text(canvas, "Even I'm asleep.", 540, 76, (l - 1.0) / 0.3)
    elif s < 10.6:
        canvas.alpha_composite(kit.forest)
        l = s - 6.0
        kit.text(canvas, "Want to know what\nyour *odds* really are?", 150, 80, l / 0.3)
        kit.screen(canvas, kit.clip("odds", l / 4.6))
    elif s < 14.0:
        canvas.alpha_composite(kit.forest)
        l = s - 10.6
        kit.text(canvas, "And I'll wake you\nonly when it *matters*.", 150, 80, l / 0.3)
        kit.screen(canvas, kit.lock_with_alert((l - 0.5) / 0.5))
    else:
        kit.end_card(canvas, (s - 14.0) / 2.8, "Sleep. I'm on watch.")


VIDEOS = {
    "01-bought-the-top": (bought_the_top, 19.0),
    "02-day-412": (day_412, 19.3),
    "03-3am": (three_am, 16.8),
}
_kit = None


def _init(raw_dir, clips):
    global _kit
    _kit = Kit(raw_dir, clips)


def _render(job):
    name, index, folder = job
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    VIDEOS[name][0](_kit, canvas, index / FPS)
    canvas.convert("RGB").save(folder / f"{index:04d}.png", compress_level=1)


def main(raw_dir, out_dir, clips):
    out_dir.mkdir(parents=True, exist_ok=True)
    encoder = Path(tempfile.gettempdir()) / "dipwise-encode-frames"
    subprocess.run(["swiftc", "-O", str(HERE / "encode_frames.swift"), "-o", str(encoder)], check=True, stderr=subprocess.DEVNULL)
    with Pool(initializer=_init, initargs=(raw_dir, clips)) as pool:
        for name, (_, length) in VIDEOS.items():
            frames = Path(tempfile.mkdtemp(prefix="dipwise-social-"))
            jobs = [(name, i, frames) for i in range(round(length * FPS))]
            for _ in pool.imap_unordered(_render, jobs, chunksize=8):
                pass
            subprocess.run([str(encoder), str(frames), str(out_dir / f"{name}.mov"), str(FPS), "social"], check=True)
            shutil.rmtree(frames)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3])
