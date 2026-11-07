"""The short ads for TikTok, Instagram Reels and YouTube Shorts, in English and German: 1080 x 1920, 30 fps. Real app
footage in Apple's iPhone frame, captions that pop word by word exactly as the voice says them, licensed music that
ducks under the voice, and an end card. Scripts are in ad_scripts.py, voices come from ad_voices.py, footage from
Scripts/record_preview.sh (English in /tmp/cap, German in /tmp/cap-de).

Run: python ad_videos.py Raw /tmp/dwvid/voice /tmp/dwvid/music ../Ads/Videos [ad] [language]
"""

import json
import math
import shutil
import subprocess
import sys
import tempfile
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import soundfile as sf
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import compose as c
from ad_scripts import ADS, END_CARD, line_text, shown

W, H = 1080, 1920
FPS = 30
RATE = 44100
HERE = Path(__file__).resolve().parent
RED = (255, 84, 90)
LEAD, GAP, END = 0.12, 0.28, 2.8
CLIP_START = {"zone": 1.3, "smart": 1.2, "odds": 1.0, "home": 1.2, "flock": 1.3, "alert": 0.0, "widgets": 0.0}


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * x * (x * (x * 6 - 15) + 10)


def spring(t, bounce=0.3):
    if t <= 0:
        return 0.0
    if t >= 1:
        return 1.0
    return 1 - math.exp(-6 * t) * math.cos(2 * math.pi * (1 + bounce) * t)


# MARK: - Timeline


def timeline(name, language, voice_dir):
    """When each line is spoken, which scene shows, and when each caption word appears."""
    entries = json.loads((voice_dir / "timings.json").read_text())[f"{name}-{language}"]
    lines, now = [], LEAD
    for index, (line, entry) in enumerate(zip(ADS[name]["lines"], entries)):
        if index and line[0] != ADS[name]["lines"][index - 1][0]:
            now += 0.12
        start, length = now, entry["seconds"]
        caption = shown(line_text(line, language)).split(" ")  # Not at no-break spaces, which keep "15 %" together.
        heard = entry["heard"]
        if heard and len(heard) == len(caption):
            times = [start + w["start"] for w in heard]
        else:
            first = heard[0]["start"] if heard else 0
            last = heard[-1]["end"] if heard else length
            total = sum(len(w) + 1 for w in caption)
            spent, times = 0, []
            for w in caption:
                times.append(start + first + (last - first) * spent / total)
                spent += len(w) + 1
        lines.append({"scene": line[0], "start": start, "end": start + length, "file": entry["file"],
                      "words": list(zip(caption, times))})
        now = start + length + GAP
    # A scene starts with the first of its lines and lasts until the next scene.
    for i, line in enumerate(lines):
        line["scene_start"] = line["start"] if i == 0 or lines[i - 1]["scene"] != line["scene"] else lines[i - 1]["scene_start"]
    total = now + END
    return lines, total


# MARK: - Sound


def tone(freq, seconds, decay):
    t = np.arange(int(seconds * RATE)) / RATE
    return np.sin(2 * np.pi * freq * t) * np.exp(-t * decay)


def chime():
    """A soft two-note glass chime, for the alert arriving."""
    out = np.zeros(int(1.4 * RATE))
    for at, f in ((0, 1318.5), (0.13, 1975.5)):
        note = tone(f, 1.2, 5) * 0.6 + tone(f * 2, 1.2, 9) * 0.18 + tone(f * 3.01, 1.2, 14) * 0.07
        i = int(at * RATE)
        out[i:i + len(note)] += note[:len(out) - i]
    return out * 0.5


def whoosh():
    rng = np.random.default_rng(7)
    n = int(0.35 * RATE)
    noise = rng.standard_normal(n)
    kernel = np.ones(24) / 24
    noise = np.convolve(noise, kernel, mode="same")
    env = np.sin(np.linspace(0, np.pi, n)) ** 2
    return noise * env * 0.16


def pop():
    t = np.arange(int(0.18 * RATE)) / RATE
    return np.sin(2 * np.pi * (300 + 900 * np.exp(-t * 30)) * t) * np.exp(-t * 26) * 0.45


def music_bed(track, seconds):
    """The track from where it's already in full swing, so the ad starts with energy, not a fade-in intro."""
    audio, rate = sf.read(track, dtype="float32")
    if audio.ndim > 1:
        audio = audio.mean(axis=1)
    assert rate == RATE
    window = RATE // 2
    levels = np.array([np.sqrt(np.mean(audio[i:i + window] ** 2)) for i in range(0, len(audio) - window, window)])
    full = np.median(levels) * 0.85
    start = next((i for i, v in enumerate(levels) if v >= full), 0) * window
    bed = audio[start:start + int(seconds * RATE)]
    if len(bed) < int(seconds * RATE) + 1:
        bed = np.concatenate([bed, np.zeros(int(seconds * RATE) + 1 - len(bed))])
    return bed / (np.sqrt(np.mean(bed ** 2)) + 1e-9)


def soundtrack(name, language, voice_dir, music_dir, lines, total, folder):
    n = int(total * RATE) + RATE
    voice = np.zeros(n)
    effects = np.zeros(n)
    for line in lines:
        audio, rate = sf.read(voice_dir / line["file"], dtype="float32")
        i = int(line["start"] * RATE)
        voice[i:i + len(audio)] += audio
    previous = None
    for line in lines:
        if line["scene"] != previous and previous is not None:
            i = max(0, int((line["scene_start"] - 0.12) * RATE))
            w = whoosh()
            effects[i:i + len(w)] += w
        if line["scene"] == "clip:alert" and line["scene"] != previous:
            i = int((line["scene_start"] + 0.45) * RATE)
            ch = chime()
            effects[i:i + len(ch)] += ch[:n - i]
        previous = line["scene"]
    end = lines[-1]["end"] + GAP
    p = pop()
    effects[int((end + 0.05) * RATE):int((end + 0.05) * RATE) + len(p)] += p
    # Voice at a steady level, gently compressed.
    rms = np.sqrt(np.mean(voice[voice != 0] ** 2)) + 1e-9
    voice = np.tanh(voice / rms * 0.16 * 1.6) / 1.6
    # Music ducks under the voice: quiet while words are spoken, fuller between them and on the end card.
    speaking = np.zeros(n)
    for line in lines:
        speaking[int((line["start"] - 0.05) * RATE):int((line["end"] + 0.1) * RATE)] = 1
    kernel = int(0.18 * RATE)
    speaking = np.convolve(speaking, np.ones(kernel) / kernel, mode="same")
    bed = music_bed(music_dir / f"{ADS[name]['music']}.wav", n / RATE)[:n]
    level = 0.045 + (0.14 - 0.045) * (1 - speaking)
    fade_in = np.clip(np.arange(n) / (0.08 * RATE), 0, 1)
    fade_out = np.clip((total * RATE - np.arange(n)) / (0.9 * RATE), 0, 1)
    mix = (voice + effects * 0.8 + bed * level) * fade_in * fade_out
    mix = mix[:int(total * RATE)]
    # About -14 dB loud, like the platforms play everything, with a soft limiter on the peaks.
    mix = mix * (0.2 / (np.sqrt(np.mean(mix ** 2)) + 1e-9))
    mix = np.tanh(mix) * 0.97
    wav, m4a = folder / "mix.wav", folder / "mix.m4a"
    sf.write(wav, np.stack([mix, mix], axis=1).astype(np.float32), RATE, subtype="PCM_16")
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "256000", str(wav), str(m4a)], check=True)
    return m4a


# MARK: - Picture


class Kit:
    def __init__(self, raw_dir, language):
        self.raw_dir, self.raw, self.language = raw_dir, c.Raw(raw_dir), language
        self.background = c.vertical_gradient((W, H), [(0, c.NIGHT_TOP), (0.55, c.NIGHT_MIDDLE), (1, c.NIGHT_BOTTOM)]).convert("RGBA")
        self.dark = c.vertical_gradient((W, H), [(0, (3, 6, 12)), (1, (6, 12, 22))]).convert("RGBA")
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse((90, 760, 990, 1660), fill=c.MINT + (46,))
        self.glow = glow.filter(ImageFilter.GaussianBlur(160))
        bezel = c.Bezel("iphone-18-pro-max")
        self.phone_h = 1440
        k = self.phone_h / bezel.image.height
        self.phone = bezel.image.resize((round(bezel.image.width * k), self.phone_h), Image.LANCZOS)
        left, top, right, bottom = bezel.box
        self.hole = (round(left * k), round(top * k), round(right * k), round(bottom * k))
        hole_size = (self.hole[2] - self.hole[0], self.hole[3] - self.hole[1])
        self.hole_mask = bezel.mask.filter(ImageFilter.MaxFilter(7)).resize(self.phone.size, Image.LANCZOS)
        self.hole_size = hole_size
        self.frames = {}
        clip_root = Path("/tmp/dwvid/frames") / language
        for name in CLIP_START:
            files = sorted((clip_root / name).glob("*.png"))
            self.frames[name] = files
        self.icon = c.app_icon_tile(Image.open(raw_dir / "app-icon.png"), 250)
        self.owls, self.words, self.cache = {}, {}, {}

    # Devices

    def phone_with(self, screen):
        layer = Image.new("RGBA", self.phone.size, (0, 0, 0, 0))
        layer.paste(screen.convert("RGB").resize(self.hole_size, Image.BILINEAR), self.hole[:2])
        layer.putalpha(self.hole_mask)
        layer.alpha_composite(self.phone)
        return layer

    def clip_frame(self, name, seconds):
        files = self.frames[name]
        index = min(len(files) - 1, max(0, round((CLIP_START[name] + seconds) * 30)))
        return Image.open(files[index])

    def place(self, canvas, layer, local, top=600, zoom=1.0):
        """A device rising into place with a little spring, then slowly drifting closer."""
        rise = spring(min(1, local / 0.5), 0.18)
        k = zoom * (1 + 0.035 * smooth(local / 6))
        if abs(k - 1) > 0.002:
            layer = layer.resize((round(layer.width * k), round(layer.height * k)), Image.BILINEAR)
        x = (W - layer.width) // 2
        y = round(top + (H - top) * (1 - rise))
        c.shadowed(canvas, layer, x, y, blur=30, offset=18, opacity=160)

    def owl(self, pose, height):
        key = (pose, height)
        if key not in self.owls:
            self.owls[key] = c.owl_image(self.raw_dir, pose, height)
        return self.owls[key]

    def still(self, key, make):
        if key not in self.cache:
            self.cache[key] = make()
        return self.cache[key]

    # Captions

    def word(self, text, size, color):
        key = (text, size, color)
        if key not in self.words:
            f = c.font(c.ROUNDED, size, "Heavy")
            probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
            width, pad = round(probe.textlength(text, font=f)) + 8, 24
            layer = Image.new("RGBA", (width + pad * 2, round(size * 1.35) + pad * 2), (0, 0, 0, 0))
            d = ImageDraw.Draw(layer)
            shadow = Image.new("RGBA", layer.size, (0, 0, 0, 0))
            ImageDraw.Draw(shadow).text((pad, pad + 5), text, font=f, fill=(0, 0, 0, 170))
            layer.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(7)))
            d.text((pad, pad), text, font=f, fill=color + (255,))
            self.words[key] = layer
        return self.words[key]

    def captions(self, canvas, words, now, top):
        """At most three rows: longer lines get a smaller size, so captions never run into the phone."""
        probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
        for size in (86, 76, 68, 60):
            f = c.font(c.ROUNDED, size, "Heavy")
            rows, row, width = [], [], 0
            for w, t in words:
                wl = probe.textlength(w + " ", font=f)
                if width + wl > 940 and row:
                    rows.append(row)
                    row, width = [], 0
                row.append((w, t, wl))
                width += wl
            rows.append(row)
            if len(rows) <= 3:
                break
        current = max((i for i, (_, t) in enumerate(words) if t <= now), default=-1)
        y, index = top, 0
        for row in rows:
            x = (W - sum(wl for *_, wl in row)) / 2
            for w, t, wl in row:
                age = now - t + 0.04
                if age > 0:
                    color = c.MINT if index == current else c.WHITE
                    layer = self.word(w, size, color)
                    k = 0.7 + 0.3 * spring(min(1, age / 0.28), 0.4)
                    frame = layer.resize((max(2, round(layer.width * k)), max(2, round(layer.height * k))), Image.BILINEAR)
                    canvas.alpha_composite(frame, (round(x + (layer.width - frame.width) / 2 - 24), round(y + (layer.height - frame.height) / 2 - 24)))
                x += wl
                index += 1
            y += round(size * 1.16)

    # Scenes

    def chart(self, canvas, local, missed, language):
        """The stock you wanted at 110 that ran away to 130."""
        left, right, top, bottom = 90, 990, 760, 1560
        lo, hi = 100, 134

        def y_of(p):
            return bottom - (p - lo) / (hi - lo) * (bottom - top)

        path = [126, 124, 125, 121, 119.5, 120, 117, 115.5, 116, 113.2, 112.4, 113.5, 112.1, 113.8]
        if missed:
            path += [116, 118.5, 117.6, 121, 123.5, 122.8, 126, 128.4, 127.6, 130]
        shown_points = 14 + (len(path) - 14) * smooth(local / 1.6) if missed else 5 + 9 * smooth(local / 2.0)
        points = [(left + (right - left) * i / 23, y_of(p)) for i, p in enumerate(path)]
        curve = c.smooth_curve(points[:max(2, min(len(points), int(shown_points) + 1))], samples=10)
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        target = y_of(110)
        for x in range(left, right, 34):
            d.line([(x, target), (x + 18, target)], fill=c.MINT + (230,), width=6)
        label = "Your price  $110" if language == "en" else "Dein Preis  110 $"
        lf = c.font(c.ROUNDED, 40, "Bold")
        tw = d.textlength(label, font=lf)
        d.rounded_rectangle((left, target + 22, left + tw + 40, target + 86), radius=32, fill=c.MINT + (255,))
        d.text((left + 20, target + 30), label, font=lf, fill=c.INK)
        d.line(curve, fill=(255, 255, 255, 60), width=34, joint="curve")
        d.line(curve, fill=(255, 255, 255, 255), width=10, joint="curve")
        ex, ey = curve[-1]
        pulse = 1 + 0.25 * math.sin(local * 8)
        d.ellipse((ex - 18 * pulse, ey - 18 * pulse, ex + 18 * pulse, ey + 18 * pulse), fill=(255, 255, 255, 255))
        if missed and local > 1.5:
            tag = "$130" if language == "en" else "130 $"
            tf = c.font(c.ROUNDED, 58, "Heavy")
            tw = d.textlength(tag, font=tf)
            a = smooth((local - 1.5) / 0.3)
            d.rounded_rectangle((ex - tw - 70, ey - 120, ex - 20, ey - 40), radius=40, fill=RED + (round(255 * a),))
            d.text((ex - tw - 45, ey - 112), tag, font=tf, fill=(255, 255, 255, round(255 * a)))
        canvas.alpha_composite(layer)

    def drop(self, canvas, local, language):
        points = [(70, 860), (180, 820), (280, 850), (380, 800), (470, 830), (560, 900), (640, 1010), (720, 1120),
                  (800, 1210), (880, 1330), (1010, 1460)]
        curve = c.smooth_curve(points, samples=12)
        shown_points = curve[:max(2, round(len(curve) * smooth(local / 1.4)))]
        shake = max(0, local - 1.2) < 0.4 and local > 1.2
        dx = math.sin(local * 70) * 8 if shake else 0
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        pts = [(x + dx, y) for x, y in shown_points]
        d.line(pts, fill=RED + (70,), width=40, joint="curve")
        d.line(pts, fill=RED + (255,), width=11, joint="curve")
        if local > 1.0:
            label = "−15%" if language == "en" else "−15 %"
            f = c.font(c.ROUNDED, 150, "Heavy")
            a = smooth((local - 1.0) / 0.25)
            d.text((W / 2 + dx, 1560), label, font=f, fill=RED + (round(255 * a),), anchor="mm")
        canvas.alpha_composite(layer)

    def night(self, canvas, local, language):
        canvas.alpha_composite(self.dark)
        screen = self.clip_frame("odds", 0).convert("RGB")
        # The pull-to-refresh spinner, again and again.
        phase = (local % 1.1) / 1.1
        screen = screen.copy()
        sd = ImageDraw.Draw(screen)
        if phase < 0.7:
            cx, cy, r = screen.width / 2, screen.height * 0.13, screen.width * 0.035
            for i in range(8):
                ang = i / 8 * 2 * math.pi + phase * 12
                a = round(255 * (i + 1) / 8)
                sd.line([(cx + math.cos(ang) * r * 0.5, cy + math.sin(ang) * r * 0.5), (cx + math.cos(ang) * r, cy + math.sin(ang) * r)],
                        fill=(a, a, a), width=max(2, round(r * 0.22)))
        phone = self.phone_with(screen)
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse((140, 700, 940, 1700), fill=(120, 170, 255, 60))
        canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(140)))
        self.place(canvas, phone, local, top=600)

    def sleep(self, canvas, local):
        c.full_moon(canvas, 800, 860, 90)
        owl = self.owl("sleep", 760)
        rise = spring(min(1, local / 0.5), 0.2)
        breath = 1 + 0.012 * math.sin(local * 2.2)
        frame = owl.resize((round(owl.width * breath), round(owl.height / breath)), Image.BILINEAR)
        c.paste_clipped(canvas, frame, (W - frame.width) // 2, round(H - frame.height + 60 + (1 - rise) * 600))
        d = ImageDraw.Draw(canvas)
        for i in range(3):
            t = (local * 0.6 + i / 3) % 1
            a = round(255 * math.sin(math.pi * t))
            d.text((640 + 60 * t + i * 10, 1080 - 220 * t), "z", font=c.font(c.ROUNDED, 46 + i * 14, "Heavy"), fill=(255, 255, 255, a))

    def watch(self, canvas, local):
        page = self.raw("watch-today")
        scroll = round(900 * smooth((local - 0.6) / 2.4))
        screen = c.watch_screen(page, time="9:41", scroll=scroll)
        bezel = self.still("watch-bezel", lambda: c.Bezel("watch-series-11"))
        device, _ = bezel.device(screen, 1100)
        self.place(canvas, device, local, top=640)

    def mac(self, canvas, local):
        """The Mac menu bar, with the Dipwise panel dropping down from Dippy's icon."""
        def make():
            shot = self.raw("mac-menu").convert("RGBA")
            shot = shot.crop(shot.getchannel("A").point(lambda a: 255 if a > 200 else 0).getbbox())
            width = 760
            shot = shot.resize((width, round(shot.height * width / shot.width)), Image.LANCZOS)
            shot.putalpha(ImageChops.multiply(shot.getchannel("A"), c.rounded_mask(shot.size, 30)))
            bar = Image.new("RGBA", (1000, 84), (0, 0, 0, 0))
            d = ImageDraw.Draw(bar)
            d.rounded_rectangle((0, 0, 999, 83), radius=26, fill=(236, 240, 245, 235))
            f = c.font(c.TEXT, 34, "Semibold")
            d.text((34, 42), "", font=f, fill=(20, 24, 30), anchor="lm")
            d.text((82, 42), "Finder", font=f, fill=(20, 24, 30), anchor="lm")
            d.text((966, 42), "Fri 9:41" if self.language == "en" else "Fr. 9:41", font=c.font(c.TEXT, 32, "Medium"), fill=(20, 24, 30), anchor="rm")
            d.rounded_rectangle((560, 12, 790, 72), radius=14, fill=(200, 207, 216, 255))
            owl = c.owl_image(self.raw_dir, "idle", 46)
            bar.alpha_composite(owl, (576, 19))
            d.text((630, 42), "$122,065", font=c.font(c.TEXT, 32, "Semibold"), fill=(20, 24, 30), anchor="lm")
            return shot, bar
        shot, bar = self.still("mac", make)
        enter = spring(min(1, local / 0.45), 0.2)
        c.shadowed(canvas, bar, (W - bar.width) // 2, round(560 - 300 * (1 - enter)), blur=20, offset=8, opacity=120)
        drop = spring(min(1, max(0, local - 0.35) / 0.5), 0.15)
        if drop > 0:
            h = max(2, round(shot.height * drop))
            panel = shot.crop((0, 0, shot.width, h))
            c.shadowed(canvas, panel, 675 - shot.width // 2, 660, blur=30, offset=18, opacity=170)

    def desk(self, canvas, local):
        bezel = self.still("duo-bezel", lambda: c.Bezel("iphone-duo-outer-landscape"))
        device = self.still("duo", lambda: bezel.device(self.raw("desk-mode"), 720)[0])
        self.place(canvas, device, local, top=900)

    def end(self, canvas, local, name, language):
        tagline = ADS[name]["end"][0 if language == "en" else 1]
        store, small = END_CARD[language]
        pop_k = spring(min(1, local / 0.5), 0.35)
        size = max(2, round(250 * pop_k))
        canvas.alpha_composite(self.icon.resize((size, size), Image.BILINEAR), ((W - size) // 2, 470 + (250 - size) // 2))
        key = ("end", name, language)
        if key not in self.cache:
            layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            d = ImageDraw.Draw(layer)
            d.text((W / 2, 780), "Dipwise", font=c.font(c.ROUNDED, 130, "Heavy"), fill=c.WHITE, anchor="ma")
            d.text((W / 2, 950), tagline, font=c.font(c.ROUNDED, 64, "Bold"), fill=c.MINT, anchor="ma")
            sf_ = c.font(c.ROUNDED, 46, "Bold")
            tw = d.textlength(store, font=sf_)
            d.rounded_rectangle((W / 2 - tw / 2 - 44, 1070, W / 2 + tw / 2 + 44, 1170), radius=50, fill=(255, 255, 255, 255))
            d.text((W / 2, 1120), store, font=sf_, fill=c.INK, anchor="mm")
            d.text((W / 2, 1230), small, font=c.font(c.ROUNDED, 34, "Medium"), fill=(170, 190, 208), anchor="ma")
            self.cache[key] = layer
        layer = self.cache[key].copy()
        layer.putalpha(layer.getchannel("A").point(lambda a: round(a * smooth(local / 0.35))))
        canvas.alpha_composite(layer)
        owl = self.owl("wave" if local < 1.4 else "wink", 560)
        rise = spring(min(1, max(0, local - 0.2) / 0.6), 0.3)
        c.paste_clipped(canvas, owl, (W - owl.width) // 2, round(H - owl.height * 0.82 + (1 - rise) * 500))


def draw_frame(kit, name, language, lines, total, index):
    now = index / FPS
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    ending = lines[-1]["end"] + GAP
    if now >= ending:
        canvas.alpha_composite(kit.background)
        canvas.alpha_composite(kit.glow)
        kit.end(canvas, now - ending, name, language)
        if now - ending < 0.2:
            canvas = slide(kit, canvas, (now - ending) / 0.2)
        return canvas.convert("RGB")
    position = max((i for i, line in enumerate(lines) if now >= line["scene_start"] - LEAD), default=0)
    line = lines[position]
    scene, local = line["scene"], now - line["scene_start"] + LEAD
    if scene == "night":
        kit.night(canvas, local, language)
    else:
        canvas.alpha_composite(kit.background)
        if scene.startswith("clip:") or scene in ("watch", "mac", "desk"):
            canvas.alpha_composite(kit.glow)
    if scene in ("chart-miss", "chart-missed"):
        missed = scene == "chart-missed"
        kit.chart(canvas, local, missed, language)
    elif scene == "drop":
        kit.drop(canvas, local, language)
    elif scene == "sleep":
        kit.sleep(canvas, local)
    elif scene.startswith("clip:"):
        clip = scene[5:]
        kit.place(canvas, kit.phone_with(kit.clip_frame(clip, max(0, local - 0.15))), local, top=560)
    elif scene == "watch":
        kit.watch(canvas, local)
    elif scene == "mac":
        kit.mac(canvas, local)
    elif scene == "desk":
        kit.desk(canvas, local)
    # Only the line being spoken is on screen; it stays until the next one starts.
    spoken = max((i for i, l in enumerate(lines) if now >= l["start"] - 0.05), default=0)
    kit.captions(canvas, lines[spoken]["words"], now, top=270 if scene not in ("chart-miss", "chart-missed", "drop") else 300)
    if position and local < 0.18 and lines[position - 1]["scene"] != scene:
        canvas = slide(kit, canvas, local / 0.18)
    return canvas.convert("RGB")


def slide(kit, canvas, progress):
    """The new scene sliding in from the right over the navy, without wrapping around."""
    base = kit.background.copy()
    shifted = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    shifted.paste(canvas, (round((1 - smooth(progress)) * W * 0.45), 0))
    base.alpha_composite(shifted)
    return base


_kit = None


def _init(raw_dir, language):
    global _kit
    _kit = Kit(raw_dir, language)


def _render(job):
    name, language, lines, total, index, folder = job
    draw_frame(_kit, name, language, lines, total, index).save(folder / f"{index:05d}.png", compress_level=1)


def extract_clips(language):
    source = Path("/tmp/cap" if language == "en" else "/tmp/cap-de")
    tool = Path(tempfile.gettempdir()) / "dipwise-extract-frames"
    if not tool.exists():
        subprocess.run(["swiftc", "-O", str(HERE / "extract_frames.swift"), "-o", str(tool)], check=True, stderr=subprocess.DEVNULL)
    for name in CLIP_START:
        folder = Path("/tmp/dwvid/frames") / language / name
        if folder.exists() and any(folder.iterdir()):
            continue
        subprocess.run([str(tool), str(source / f"clip-{name}.mov"), str(folder), "660", "1434"], check=True)


def main(raw_dir, voice_dir, music_dir, out_dir, only=None, only_language=None):
    out_dir.mkdir(parents=True, exist_ok=True)
    encoder = Path(tempfile.gettempdir()) / "dipwise-encode-frames"
    subprocess.run(["swiftc", "-O", str(HERE / "encode_frames.swift"), "-o", str(encoder)], check=True, stderr=subprocess.DEVNULL)
    for language in ("en", "de"):
        if only_language and language != only_language:
            continue
        extract_clips(language)
        with Pool(initializer=_init, initargs=(raw_dir, language)) as pool:
            for name in ADS:
                if only and name != only:
                    continue
                folder = Path(tempfile.mkdtemp(prefix="dipwise-ad-"))
                frames = folder / "frames"
                frames.mkdir()
                lines, total = timeline(name, language, voice_dir)
                m4a = soundtrack(name, language, voice_dir, music_dir, lines, total, folder)
                jobs = [(name, language, lines, total, i, frames) for i in range(round(total * FPS))]
                for _ in pool.imap_unordered(_render, jobs, chunksize=8):
                    pass
                target = out_dir / language / f"{name}.mov"
                target.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([str(encoder), str(frames), str(target), str(FPS), "social", str(m4a)], check=True)
                shutil.rmtree(folder)
                print(language, name, round(total, 1), "s", flush=True)


if __name__ == "__main__":
    args = sys.argv[1:] + [None] * (6 - len(sys.argv[1:]))
    main(Path(args[0]), Path(args[1]), Path(args[2]), Path(args[3]), args[4] or None, args[5] or None)
