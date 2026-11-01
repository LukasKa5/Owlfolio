"""Vertical videos for TikTok, Instagram Reels and YouTube Shorts: 1080 x 1920, 60 fps, with their own soundtrack. The
voices come from macOS's speech synthesizer, and the music and sound effects are synthesized here, so nothing is
licensed from anyone. Every video is a script: each line's spoken length sets the timing, the captions pop word by word
with the voice, and the characters squash and sway to it. App footage comes from Scripts/record_preview.sh.

Run: python3 Marketing/ScreenshotStudio/social_videos.py Marketing/ScreenshotStudio/Raw Marketing/Ads/Videos /tmp/cap
"""

import glob
import math
import random
import shutil
import subprocess
import sys
import tempfile
import wave
from dataclasses import dataclass, field
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import compose as c

W, H = 1080, 1920
FPS = 60
RATE = 44100
HERE = Path(__file__).resolve().parent
RED = (255, 84, 90)
VOICES = {"dippy": ("Fred", 168, 1.0), "greg": ("Junior", 195, 1.14), "none": ("Fred", 170, 1.0)}


@dataclass
class Beat:
    who: str
    text: str
    scene: str
    pose: str = "idle"
    gap: float = 0.3
    sfx: list = field(default_factory=list)
    caption: bool = True


# MARK: - The scripts

SCRIPTS = {
    # Our own parody of the confrontation format: same tension, our own characters and words.
    "04-who-told-you": ([
        Beat("dippy", "Who told you you can buy here?", "dippy", "look-left", sfx=[("boing", 0)]),
        Beat("greg", "Uh. A guy on the internet.", "greg", "surprise"),
        Beat("dippy", "What guy?", "dippy", "idle"),
        Beat("greg", "Chad. He has a Lamborghini in his profile picture.", "greg", "look-up"),
        Beat("dippy", "Is it his Lamborghini?", "dippy", "look-left"),
        Beat("greg", "It's rented.", "greg", "blush", gap=0.5),
        Beat("dippy", "Where is your plan?", "dippy", "idle"),
        Beat("greg", "This is my plan.", "chart", "surprise", gap=1.1, sfx=[("trombone", 1.0)]),
        Beat("dippy", "Give me your phone.", "dippy", "wings", sfx=[("whoosh", 0)]),
        Beat("dippy", "You drag where you would actually buy.", "clip:zone", gap=0.8),
        Beat("dippy", "Then you go away. And I tell you when.", "lock", gap=0.5, sfx=[("ding", 1.2)]),
        Beat("greg", "Can I buy here now?", "greg", "wave"),
        Beat("dippy", "Only in the zone.", "dippy", "wink", gap=0.5, sfx=[("boing", 0.7)]),
        Beat("dippy", "Dipwise.", "end", gap=2.2, caption=False, sfx=[("ding", 0.1)]),
    ], "Your plan beats Chad's."),
    "01-bought-the-top": ([
        Beat("none", "You bought the top.", "crash", gap=0.2, sfx=[("trombone", 0.5)]),
        Beat("none", "Again.", "crash", gap=0.5),
        Beat("dippy", "Hi. I am Dippy. Next time, tell me your price first.", "dippy", "wave", sfx=[("boing", 0)]),
        Beat("dippy", "Drag where you would really buy.", "clip:zone", gap=0.9),
        Beat("dippy", "Now close the app. Go live your life.", "sleep", gap=0.5),
        Beat("dippy", "I will tell you when it dips.", "lock", gap=0.8, sfx=[("ding", 0.8)]),
        Beat("dippy", "Dipwise.", "end", gap=2.2, caption=False, sfx=[("ding", 0.1)]),
    ], "Buy the dip with a plan."),
    "02-day-412": ([
        Beat("dippy", "Day four hundred twelve of watching your stocks for you.", "dippy", "idle"),
        Beat("dippy", "You opened your broker forty seven times today.", "dippy", "look-left"),
        Beat("dippy", "Nothing happened. Forty seven times.", "dippy", "idle", gap=0.6, sfx=[("boing", 2.6)]),
        Beat("dippy", "I am an owl. I literally only do this.", "dippy", "look-up"),
        Beat("dippy", "It is still four point seven percent from your buy zone.", "widgets", gap=0.5),
        Beat("dippy", "Put the phone down. I have got this.", "dippy", "wink", gap=0.4, sfx=[("boing", 1.8)]),
        Beat("dippy", "Dipwise.", "end", gap=2.2, caption=False, sfx=[("ding", 0.1)]),
    ], "Your stock-watching owl."),
    "03-3am": ([
        Beat("none", "Three twelve A M. You are refreshing a stock chart.", "night", gap=0.5),
        Beat("dippy", "The market is closed. Even I am asleep.", "sleep", gap=0.5),
        Beat("dippy", "Want to know your real odds?", "clip:odds", gap=0.9),
        Beat("dippy", "I will wake you only when it matters.", "lock", gap=0.7, sfx=[("ding", 0.8)]),
        Beat("dippy", "Dipwise.", "end", gap=2.2, caption=False, sfx=[("ding", 0.1)]),
    ], "Sleep. I'm on watch."),
}


# MARK: - Sound

def speak(who, text, folder):
    voice, rate, pitch = VOICES[who]
    path = folder / "line.wav"
    subprocess.run(["say", "-v", voice, "-r", str(rate), "--data-format=LEI16@44100", "-o", str(path), text], check=True)
    with wave.open(str(path)) as w:
        samples = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
    if pitch != 1.0:
        samples = np.interp(np.arange(0, len(samples), pitch), np.arange(len(samples)), samples)
    return samples.astype(np.float32)


def tone(freq, seconds, decay=8.0, shape="sine"):
    t = np.arange(int(seconds * RATE)) / RATE
    wave_ = np.sin(2 * np.pi * freq * t)
    if shape == "wood":
        wave_ = 0.8 * wave_ + 0.3 * np.sin(4 * np.pi * freq * t) + 0.12 * np.sin(8 * np.pi * freq * t)
    return wave_ * np.exp(-decay * t)


def sound_effect(name):
    rng = np.random.default_rng(3)
    if name == "ding":
        return 0.5 * tone(1320, 0.8, 5) + 0.35 * tone(1760, 0.8, 7)
    if name == "boing":
        t = np.arange(int(0.45 * RATE)) / RATE
        return 0.5 * np.sin(2 * np.pi * np.cumsum(220 + 260 * np.sin(t * 26) * np.exp(-5 * t)) / RATE) * np.exp(-6 * t)
    if name == "whoosh":
        n = int(0.3 * RATE)
        noise = np.convolve(rng.normal(0, 1, n), np.ones(30) / 30, mode="same")
        return 1.1 * noise * np.sin(np.linspace(0, np.pi, n)) ** 2
    if name == "trombone":
        parts = []
        for freq, seconds in [(233, 0.32), (220, 0.32), (208, 0.32), (196, 0.95)]:
            t = np.arange(int(seconds * RATE)) / RATE
            wobble = 1 + (0.015 * np.sin(2 * np.pi * 6 * t) if seconds > 0.5 else 0)
            phase = 2 * np.pi * np.cumsum(freq * wobble) / RATE
            note = sum(np.sin(phase * k) / k for k in range(1, 7)) * np.minimum(1, t * 30) * np.minimum(1, (seconds - t) * 12)
            parts.append(note)
        return 0.22 * np.concatenate(parts)
    return np.zeros(1)


def music(seconds, seed):
    """A light original marimba loop over a soft bass and shaker: cheerful, simple, and easy to talk over."""
    beat = 60 / 118
    roots = [130.81, 110.0, 87.31, 98.0]
    chords = [[0, 4, 7], [0, 3, 7], [0, 4, 7], [0, 4, 7]]
    out = np.zeros(int((seconds + 2) * RATE))
    rng = random.Random(seed)
    pattern = [0, 2, 1, 2, 0, 1, 2, 1]
    noise = np.random.default_rng(seed)
    step = 0
    while step * beat / 2 < seconds:
        at = int(step * beat / 2 * RATE)
        bar = (step // 8) % 4
        root, chord = roots[bar], chords[bar]
        if pattern[step % 8] is not None and (step % 8 != 5 or rng.random() < 0.7):
            freq = root * 4 * 2 ** (chord[pattern[step % 8]] / 12)
            note = 0.2 * tone(freq, 0.45, 9, "wood")
            out[at:at + len(note)] += note[:len(out) - at]
        if step % 4 == 0:
            note = 0.2 * tone(root / 2 * 2, 0.5, 4)
            out[at:at + len(note)] += note[:len(out) - at]
        if step % 2 == 1:
            n = int(0.035 * RATE)
            hat = 0.035 * noise.normal(0, 1, n) * np.exp(-np.arange(n) / n * 5)
            out[at:at + n] += hat[:len(out) - at]
        step += 1
    return out


def build_soundtrack(name, folder):
    beats = SCRIPTS[name][0]
    tracks, times, cursor = [], [], 0.25
    for beat in beats:
        voice = speak(beat.who, beat.text, folder)
        length = len(voice) / RATE
        times.append((cursor, length, cursor + length + beat.gap))
        tracks.append(voice)
        cursor += length + beat.gap
    total = cursor
    voice_mix = np.zeros(int((total + 1) * RATE))
    effects = np.zeros_like(voice_mix)
    envelopes = []
    for beat, voice, (start, length, _) in zip(beats, tracks, times):
        at = int(start * RATE)
        voice_mix[at:at + len(voice)] += voice
        hop = RATE // FPS
        env = np.array([np.sqrt(np.mean(voice[i:i + hop] ** 2)) for i in range(0, max(1, len(voice) - hop), hop)])
        envelopes.append(np.clip(env / (env.max() + 1e-6), 0, 1).tolist())
        for effect, offset in beat.sfx:
            s = sound_effect(effect)
            b = int((start + offset) * RATE)
            effects[b:b + len(s)] += s[:max(0, len(effects) - b)]
    backing = music(total + 1, sum(map(ord, name)))[:len(voice_mix)]
    level = np.convolve(np.abs(voice_mix), np.ones(RATE // 6) / (RATE // 6), mode="same")
    backing = backing * (1 - 0.72 * np.clip(level * 14, 0, 1))
    fade = np.minimum(1, (total + 0.6 - np.arange(len(backing)) / RATE) / 1.2).clip(0, 1)
    mix = voice_mix * 0.95 + effects * 0.7 + backing * 0.8 * fade
    mix = np.tanh(mix * 1.15) * 0.92
    stereo = (np.stack([mix, mix], axis=1) * 32767).astype(np.int16)
    wav = folder / "mix.wav"
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(stereo.tobytes())
    m4a = folder / "mix.m4a"
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "256000", str(wav), str(m4a)], check=True)
    return times, envelopes, total, m4a


# MARK: - Picture

def spring(t, bounce=0.42):
    """Overshoots and settles, like a real object with some give."""
    if t <= 0:
        return 0.0
    if t >= 1:
        return 1.0
    return 1 - math.exp(-6 * t) * math.cos(2 * math.pi * (1.2 + bounce) * t)


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * x * (x * (x * 6 - 15) + 10)


class Kit:
    def __init__(self, raw_dir, clips):
        self.raw_dir, self.raw = raw_dir, c.Raw(raw_dir)
        self.forest = c.ForestStory((W, H), 1, 1100).canvas
        self.dark = c.vertical_gradient((W, H), [(0, (3, 8, 16)), (1, (8, 20, 34))])
        self.clips = {n: sorted(glob.glob(f"{clips}/f-{n}/*.png")) for n in ("zone", "odds")}
        self.mask = c.rounded_mask((780, round(780 * 2868 / 1320)), 72)
        self.lock = c.localized_lock_screen(self.raw, raw_dir, "en")
        self.card = c.lock_alert_card(raw_dir, "en", width=930, logical=330, body=c.SEARCH_ALERT["en"])
        self.icon = c.app_icon_tile(Image.open(raw_dir / "app-icon.png"), 230)
        self.widgets = c.fill_black_bottom(self.raw("iphone-home-widgets"))
        self.owls, self.words, self.statics = {}, {}, {}

    def owl(self, pose, greg=False):
        key = (pose, greg)
        if key not in self.owls:
            image = c.owl_image(self.raw_dir, pose, 1200)
            if greg:
                # Greg: a browner, slightly worried cousin who faces the other way.
                r, g, b, a = image.split()
                image = Image.merge("RGBA", (r.point(lambda v: round(v * 0.88)), g.point(lambda v: round(v * 0.7)), b.point(lambda v: round(v * 0.52)), a))
                image = image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            self.owls[key] = image
        return self.owls[key]

    def actor(self, canvas, pose, height, cx, bottom, t, env, greg=False, enter=1.0):
        """An owl who breathes, and squashes and sways as he talks. `bottom` is where his base rests."""
        if pose == "idle" and (t % 2.9) < 0.11:
            pose = "sleep"
        image = self.owl(pose, greg)
        breath = 0.008 * math.sin(t * 2.4)
        sy = 1 + breath + 0.045 * env
        sx = 1 - breath * 0.7 - 0.03 * env
        w, h = round(height * image.width / image.height * sx), round(height * sy * max(0.01, enter))
        frame = image.resize((max(2, w), max(2, h)), Image.Resampling.BILINEAR)
        angle = math.sin(t * 7.3) * 2.2 * env + math.sin(t * 1.3) * 0.7
        frame = frame.rotate(angle, resample=Image.Resampling.BILINEAR, expand=True)
        c.paste_clipped(canvas, frame, round(cx - frame.width / 2), round(bottom - frame.height + (frame.height - h) / 2))

    def word(self, text, size, color):
        key = (text, size, color)
        if key not in self.words:
            f = c.font(c.ROUNDED, size, "Bold")
            probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
            width, pad = round(probe.textlength(text, font=f)) + 8, 22
            layer = Image.new("RGBA", (width + pad * 2, round(size * 1.4) + pad * 2), (0, 0, 0, 0))
            d = ImageDraw.Draw(layer)
            d.text((pad, pad), text, font=f, fill=(4, 12, 24, 255), stroke_width=9, stroke_fill=(4, 12, 24, 255))
            d.text((pad, pad), text, font=f, fill=color + (255,))
            self.words[key] = layer
        return self.words[key]

    def captions(self, canvas, text, progress, top=230):
        """TikTok-style captions: words pop in with the voice, and the current one is mint."""
        words, size = text.split(), 84
        f = c.font(c.ROUNDED, size, "Bold")
        probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
        lines, line, width = [], [], 0
        for w_ in words:
            wl = probe.textlength(w_ + " ", font=f)
            if width + wl > 900 and line:
                lines.append(line); line, width = [], 0
            line.append((w_, wl)); width += wl
        lines.append(line)
        total = sum(len(w_) + 1 for w_ in words)
        spoken, y = 0, top
        for line in lines:
            x = (W - sum(l for _, l in line)) / 2
            for w_, wl in line:
                start = spoken / total
                spoken += len(w_) + 1
                end = spoken / total
                t = (progress - start) * 9
                if t > 0:
                    color = c.MINT if start <= progress < end else c.WHITE
                    layer = self.word(w_, size, color)
                    k = 0.72 + 0.28 * spring(min(1, t))
                    frame = layer.resize((max(2, round(layer.width * k)), max(2, round(layer.height * k))), Image.Resampling.BILINEAR)
                    canvas.alpha_composite(frame, (max(0, round(x + (layer.width - frame.width) / 2 - 22)), round(y + (layer.height - frame.height) / 2 - 22)))
                x += wl
            y += round(size * 1.18)

    def screen(self, canvas, image, local, top=470):
        rise = spring(min(1, local / 0.55), 0.2)
        image = image.convert("RGBA").resize(self.mask.size, Image.Resampling.BILINEAR)
        image.putalpha(self.mask)
        y = round(H - (H - top) * rise)
        c.shadowed(canvas, image, (W - image.width) // 2, y, blur=26, offset=14, opacity=150)

    def lock_alert(self, t):
        image = self.lock.convert("RGBA").resize((1320, 2868))
        drop = spring(max(0, min(1, t)), 0.25)
        if t > 0:
            card = self.card.resize((1230, round(self.card.height * 1230 / self.card.width)), Image.Resampling.BILINEAR)
            c.paste_clipped(image, card, 45, round(-card.height + (790 + card.height) * drop))
        return image

    def crash(self, canvas, t, shake):
        points = [(40, 1160), (150, 1110), (250, 1130), (350, 1010), (450, 1040), (560, 880), (650, 790), (730, 720),
                  (790, 930), (850, 1090), (930, 1280), (1040, 1480)]
        curve = c.smooth_curve(points, samples=14)
        shown = curve[:max(2, round(len(curve) * smooth(t)))]
        offset = (math.sin(shake * 61) * 9 * max(0, t - 0.7), math.cos(shake * 47) * 9 * max(0, t - 0.7))
        shown = [(x + offset[0], y + offset[1]) for x, y in shown]
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        d.line(shown, fill=RED + (60,), width=46, joint="curve")
        d.line(shown, fill=RED + (255,), width=13, joint="curve")
        ex, ey = shown[-1]
        d.ellipse((ex - 20, ey - 20, ex + 20, ey + 20), fill=c.WHITE)
        canvas.alpha_composite(layer)

    def end(self, canvas, line, t, env):
        canvas.alpha_composite(self.forest)
        pop = spring(min(1, t / 0.5))
        size = max(2, round(230 * pop))
        canvas.alpha_composite(self.icon.resize((size, size), Image.Resampling.BILINEAR), ((W - size) // 2, 420 + (230 - size) // 2))
        probe = {"line": line}
        key = ("end", line)
        if key not in self.statics:
            layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            d = ImageDraw.Draw(layer)
            d.text((W / 2, 680), "Dipwise", font=c.font(c.ROUNDED, 124, "Bold"), fill=c.WHITE, anchor="ma")
            d.text((W / 2, 845), line, font=c.font(c.ROUNDED, 60, "Semibold"), fill=c.MINT, anchor="ma")
            d.text((W / 2, 945), "No login. No ads. On the App Store.", font=c.font(c.ROUNDED, 42, "Medium"), fill=(190, 208, 222), anchor="ma")
            d.text((W / 2, 1020), "Not investment advice.", font=c.font(c.ROUNDED, 32, "Medium"), fill=(150, 174, 192), anchor="ma")
            self.statics[key] = layer
        layer = self.statics[key].copy()
        layer.putalpha(layer.getchannel("A").point(lambda a: round(a * smooth(t / 0.35))))
        canvas.alpha_composite(layer)
        self.actor(canvas, "wink" if 0.9 < t < 1.3 else "idle", 720, W / 2, H + 180, t, env, enter=spring(min(1, t / 0.6)))


def draw_frame(kit, name, times, envelopes, index):
    beats, line = SCRIPTS[name]
    now = index / FPS
    position = 0
    for i, (start, _, end) in enumerate(times):
        if now >= start - 0.25:
            position = i
    beat, (start, length, end), env_list = beats[position], times[position], envelopes[position]
    local = now - start + 0.25
    speech = now - start
    env = env_list[min(len(env_list) - 1, int(speech * FPS))] if 0 <= speech < length and env_list else 0.0
    progress = (speech / max(length, 0.01)) if speech >= 0 else 0
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    scene = beat.scene
    if scene in ("crash", "night", "chart"):
        canvas.alpha_composite(kit.dark)
    elif scene != "end":
        canvas.alpha_composite(kit.forest)
    enter = spring(min(1, local / 0.45), 0.35)
    if scene == "dippy":
        kit.actor(canvas, beat.pose, 1180 + 90 * (1 - min(1, local / 0.2)), W / 2, H + 300, local, env, enter=enter)
    elif scene == "greg":
        kit.actor(canvas, beat.pose, 1080 + 90 * (1 - min(1, local / 0.2)), W / 2, H + 260, local, env, greg=True, enter=enter)
    elif scene == "chart":
        kit.crash(canvas, (local - 0.1) / 1.0, now)
        kit.actor(canvas, beat.pose, 380, 250, H + 90, local, env, greg=True, enter=enter)
    elif scene == "crash":
        total = times[1][2] - times[0][0] if position == 0 else 1.5
        kit.crash(canvas, (now - times[0][0]) / 1.4, now)
    elif scene == "sleep":
        c.full_moon(canvas, 830, 620, 74)
        kit.actor(canvas, "sleep", 1050, W / 2, H + 240, local, 0, enter=enter)
    elif scene == "clip:zone" or scene == "clip:odds":
        frames = kit.clips[scene[5:]]
        kit.screen(canvas, Image.open(frames[min(len(frames) - 1, round(max(0, local) / (end - start + 0.25) * (len(frames) - 1)))]), local)
    elif scene == "widgets":
        kit.screen(canvas, kit.widgets, local)
    elif scene == "lock":
        at = next((o for e, o in beat.sfx if e == "ding"), 0.8)
        kit.screen(canvas, kit.lock_alert((speech - at + 0.15) / 0.4), local)
    elif scene == "night":
        pass
    elif scene == "end":
        kit.end(canvas, line, local, env)
    if beat.caption:
        kit.captions(canvas, beat.text, min(1.0, progress) if speech >= 0 else 0)
    # A quick whip pan into each new place.
    previous = beats[position - 1].scene if position else None
    if scene != previous and local < 0.16:
        shift = round((1 - smooth(local / 0.16)) * W)
        canvas = ImageChops.offset(canvas, shift, 0)
    return canvas.convert("RGB")


_kit = None


def _init(raw_dir, clips):
    global _kit
    _kit = Kit(raw_dir, clips)


def _render(job):
    name, times, envelopes, index, folder = job
    draw_frame(_kit, name, times, envelopes, index).save(folder / f"{index:05d}.png", compress_level=1)


def main(raw_dir, out_dir, clips, only=None):
    out_dir.mkdir(parents=True, exist_ok=True)
    encoder = Path(tempfile.gettempdir()) / "dipwise-encode-frames"
    subprocess.run(["swiftc", "-O", str(HERE / "encode_frames.swift"), "-o", str(encoder)], check=True, stderr=subprocess.DEVNULL)
    with Pool(initializer=_init, initargs=(raw_dir, clips)) as pool:
        for name in SCRIPTS:
            if only and name != only:
                continue
            folder = Path(tempfile.mkdtemp(prefix="dipwise-social-"))
            frames = folder / "frames"
            frames.mkdir()
            times, envelopes, total, m4a = build_soundtrack(name, folder)
            jobs = [(name, times, envelopes, i, frames) for i in range(round(total * FPS))]
            for _ in pool.imap_unordered(_render, jobs, chunksize=16):
                pass
            subprocess.run([str(encoder), str(frames), str(out_dir / f"{name}.mov"), str(FPS), "social", str(m4a)], check=True)
            shutil.rmtree(folder)
            print(name, round(total, 1), "s")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else None)
