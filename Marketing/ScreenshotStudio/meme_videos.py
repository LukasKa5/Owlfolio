"""Meme-format ads for TikTok, Instagram Reels and YouTube Shorts, in English and German: no narrator, big on-screen
text that lands in the first second, fast cuts, a joke every investor knows, sound effects and music, then the real app.
That's the format that stops the scroll on those platforms, and it needs no voice (the German voice never sounded
natural). Reuses the app footage, devices and end card from ad_videos.py.

Run: python meme_videos.py Raw /tmp/dwvid/music ../Ads/Videos/memes [meme] [language]
"""

import math
import shutil
import subprocess
import sys
import tempfile
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import soundfile as sf
from PIL import Image, ImageChops, ImageDraw

import ad_videos as base
import compose as c
from ad_videos import FPS, H, RATE, RED, W, smooth, spring

GAP = 0.08
END = 2.6

# (scene, English, German, seconds, sound effects at the start of the beat)
MEMES = {
    "bought-the-top": {
        "music": 738,
        "end": ("Buy the dip. With a plan.", "Kauf den Dip. Mit Plan."),
        "beats": [
            ("pump", "POV: you finally buy NVIDIA", "POV: Du kaufst endlich NVIDIA", 2.3, ["pop"]),
            ("dump", "NVIDIA, five minutes later:", "NVIDIA, fünf Minuten später:", 2.3, ["scratch"]),
            ("owl:surprise", "Dippy: “Who taught you to buy like that?”", "Dippy: „Wer hat dir beigebracht, so zu kaufen?“", 2.5, ["boom"]),
            ("clip:zone", "Set the price you'd actually buy at.", "Leg fest, wo du wirklich kaufen würdest.", 2.7, ["whoosh"]),
            ("clip:alert", "Dippy taps you the moment it gets there.", "Dippy meldet sich, sobald es so weit ist.", 2.5, ["chime"]),
        ],
    },
    "47-times": {
        "music": 282,
        "end": ("Sleep. Dippy's on watch.", "Schlaf. Dippy hält Wache."),
        "beats": [
            ("card", "Me: “I invest long-term.”", "Ich: „Ich investiere langfristig.“", 2.1, ["pop"]),
            ("counter", "Also me, opening my broker today:", "Auch ich, heute in der Broker-App:", 2.9, []),
            ("owl:look-left", "Dippy: “It moved 0.2%.”", "Dippy: „Sie hat sich um 0,2 % bewegt.“", 2.3, ["boom"]),
            ("sleep", "Let the owl watch. Go live your life.", "Lass die Eule aufpassen. Leb dein Leben.", 2.5, ["whoosh"]),
            ("clip:widgets", "Your plans at a glance. No refreshing.", "Deine Pläne auf einen Blick. Ohne Dauer-Refresh.", 2.5, ["pop"]),
        ],
    },
    "job-interview": {
        "music": 1168,
        "end": ("Your stock-watching owl.", "Deine Börsen-Eule."),
        "beats": [
            ("owl:idle", "Dippy's job interview", "Dippys Vorstellungsgespräch", 2.0, ["pop"]),
            ("owl:look-left", "“Why should we hire you?”", "„Warum sollten wir dich einstellen?“", 2.0, []),
            ("owl:wink", "Dippy: “I watch your stocks, so you don't have to.”", "Dippy: „Ich beobachte deine Aktien, damit du es nicht musst.“", 2.6, ["pop"]),
            ("owl:look-up", "“Any weaknesses?”", "„Irgendwelche Schwächen?“", 1.8, []),
            ("sleep", "Dippy: “I sleep when the market is closed.”", "Dippy: „Ich schlafe, wenn die Börse zu ist.“", 2.4, ["boom"]),
            ("clip:zone", "Hired. Set your buy zone.", "Eingestellt. Leg deine Kaufzone fest.", 2.5, ["whoosh"]),
            ("clip:alert", "He taps you when it's time.", "Er meldet sich, wenn es so weit ist.", 2.3, ["chime"]),
        ],
    },
    "sold-the-bottom": {
        "music": 738,
        "end": ("Buy the dip. With a plan.", "Kauf den Dip. Mit Plan."),
        "beats": [
            ("card", "Telling Dippy I sold everything at −20%", "Wenn ich Dippy erzähle, dass ich bei −20 % alles verkauft habe", 2.4, ["pop"]),
            ("zoom:surprise", "", "", 2.2, ["boom"]),
            ("owl:look-down", "Dippy: “Next time, tell me your plan first.”", "Dippy: „Sag mir nächstes Mal vorher deinen Plan.“", 2.5, []),
            ("clip:zone", "Where you'd buy. Where you'd sell.", "Wo du kaufst. Wo du verkaufst.", 2.6, ["whoosh"]),
            ("clip:alert", "Then let the owl watch.", "Dann lass die Eule aufpassen.", 2.3, ["chime"]),
        ],
    },
    "iphone-duo": {
        "music": 175,
        "end": ("Built for iPhone Duo.", "Gemacht für das iPhone Duo."),
        "beats": [
            ("duo:inner", "POV: you got the new iPhone Duo", "POV: Du hast das neue iPhone Duo", 2.4, ["pop"]),
            ("duo:desk", "Stand it up like a tent…", "Stell es auf wie ein Zelt …", 2.3, ["whoosh"]),
            ("duo:desk", "…and it's your stock ticker.", "… und es ist dein Börsenticker.", 2.5, []),
            ("duo:plans", "Your plans, live on your desk.", "Deine Pläne, live auf dem Schreibtisch.", 2.4, ["whoosh"]),
            ("duo:flock", "And what the whole Flock thinks.", "Und was der ganze Schwarm denkt.", 2.4, ["whoosh"]),
        ],
    },
    "rsi-explained": {
        "music": 1168,
        "end": ("Dippy explains. You decide.", "Dippy erklärt. Du entscheidest."),
        "beats": [
            ("owl:wave", "RSI in 15 seconds, explained by an owl", "RSI in 15 Sekunden, erklärt von einer Eule", 2.4, ["pop"]),
            ("rsi:low", "Below 30: the stock fell fast. Traders call it oversold.", "Unter 30: Die Aktie ist schnell gefallen. Man nennt das überverkauft.", 3.2, ["whoosh"]),
            ("rsi:high", "Above 70: it rose fast. Overbought.", "Über 70: Sie ist schnell gestiegen. Überkauft.", 2.8, ["whoosh"]),
            ("owl:wink", "Dippy: “A hint to look closer. Not a buy button.”", "Dippy: „Ein Hinweis, genauer hinzusehen. Kein Kaufknopf.“", 2.8, ["pop"]),
            ("clip:smart", "Dipwise taps you when it happens.", "Dipwise meldet sich, wenn es passiert.", 2.5, ["chime"]),
        ],
    },
    "buy-zone-explained": {
        "music": 282,
        "end": ("Buy the dip. With a plan.", "Kauf den Dip. Mit Plan."),
        "beats": [
            ("owl:idle", "What's a buy zone? 15 seconds.", "Was ist eine Kaufzone? 15 Sekunden.", 2.2, ["pop"]),
            ("zone:draw", "The price range where you'd happily buy.", "Der Preisbereich, in dem du gerne kaufen würdest.", 3.0, ["whoosh"]),
            ("zone:enter", "When the price dips into it, that's your moment.", "Fällt der Kurs hinein, ist dein Moment gekommen.", 3.0, ["chime"]),
            ("owl:wink", "Dippy: “You decide once. I watch every day.”", "Dippy: „Du entscheidest einmal. Ich passe jeden Tag auf.“", 2.6, ["pop"]),
            ("clip:zone", "Drag the handles. Done.", "Griffe ziehen. Fertig.", 2.4, ["whoosh"]),
        ],
    },
    "did-you-know": {
        "music": 175,
        "end": ("Dips are normal. Have a plan.", "Dips sind normal. Hab einen Plan."),
        "beats": [
            ("owl:look-up", "Did you know?", "Wusstest du?", 1.8, ["pop"]),
            ("stat:drop", "In an average year since 1980, the S&P 500 fell about 14% at some point…", "In einem durchschnittlichen Jahr seit 1980 fiel der S&P 500 irgendwann um etwa 14 % …", 3.4, ["whoosh"]),
            ("stat:up", "…and still ended most of those years higher.", "… und schloss die meisten dieser Jahre trotzdem im Plus.", 2.8, ["chime"]),
            ("owl:wink", "Dippy: “Dips are normal. Panic is optional.”", "Dippy: „Dips sind normal. Panik ist optional.“", 2.6, ["pop"]),
            ("clip:zone", "Have a plan for the next one.", "Hab einen Plan für den nächsten.", 2.4, ["whoosh"]),
        ],
    },
    "savings-plan": {
        "music": 1168,
        "end": ("Buy the dip. With a plan.", "Kauf den Dip. Mit Plan."),
        "beats": [
            ("split", "The market drops 3%.", "Der Markt fällt 3 %.", 3.0, ["scratch"]),
            ("owl:wink", "Dippy: “Breathe. You have a plan.”", "Dippy: „Atmen. Du hast einen Plan.“", 2.3, ["pop"]),
            ("clip:zone", "Decide where you'd buy more, before it drops.", "Leg fest, wo du nachkaufst, bevor es fällt.", 2.8, ["whoosh"]),
            ("clip:alert", "Then buy the dip calmly when it comes.", "Und kauf den Dip entspannt, wenn er kommt.", 2.5, ["chime"]),
        ],
    },
}


def timeline(name, language):
    lines, now = [], 0.0
    for scene, en, de, seconds, sfx in MEMES[name]["beats"]:
        text = en if language == "en" else de
        words = text.replace(" ", " ").split(" ")
        # Meme captions land at once: the whole line pops in within a quarter of a second.
        times = [now + 0.05 + i * min(0.04, 0.25 / max(len(words), 1)) for i in range(len(words))]
        lines.append({"scene": scene, "start": now, "end": now + seconds, "scene_start": now, "words": list(zip(words, times)), "sfx": sfx})
        now += seconds + GAP
    return lines, now + END


# MARK: - Sound


def scratch():
    rng = np.random.default_rng(3)
    n = int(0.45 * RATE)
    t = np.arange(n) / RATE
    noise = np.convolve(rng.standard_normal(n), np.ones(12) / 12, mode="same")
    sweep = np.sin(2 * np.pi * (900 - 1500 * t) * t)
    return (noise * 0.6 + sweep * 0.4) * np.exp(-t * 5) * 0.5


def boom():
    t = np.arange(int(0.9 * RATE)) / RATE
    return (np.sin(2 * np.pi * (55 + 40 * np.exp(-t * 12)) * t) * np.exp(-t * 4) * 0.9
            + np.random.default_rng(5).standard_normal(len(t)) * np.exp(-t * 30) * 0.15)


def tick():
    t = np.arange(int(0.05 * RATE)) / RATE
    return np.sin(2 * np.pi * 2400 * t) * np.exp(-t * 120) * 0.35


EFFECTS = {"pop": base.pop, "chime": base.chime, "whoosh": base.whoosh, "scratch": scratch, "boom": boom}


def soundtrack(name, music_dir, lines, total, folder):
    n = int(total * RATE) + RATE
    effects = np.zeros(n)
    for line in lines:
        for effect in line["sfx"]:
            sound = EFFECTS[effect]()
            i = int((line["start"] + (0.35 if effect == "chime" else 0)) * RATE)
            effects[i:i + len(sound)] += sound[:max(0, n - i)]
        if line["scene"] == "counter":
            # A tap for every time the app gets opened, faster and faster.
            for k in range(1, 48):
                at = line["start"] + 2.4 * (k / 47) ** 0.7
                sound = tick()
                i = int(at * RATE)
                effects[i:i + len(sound)] += sound
    bed = base.music_bed(music_dir / f"{MEMES[name]['music']}.wav", n / RATE)[:n]
    mix = bed * 0.17 + effects * 0.9
    fade_out = np.clip((total * RATE - np.arange(n)) / (0.9 * RATE), 0, 1)
    mix = (mix * fade_out)[:int(total * RATE)]
    mix = np.tanh(mix * (0.2 / (np.sqrt(np.mean(mix ** 2)) + 1e-9))) * 0.97
    wav, m4a = folder / "mix.wav", folder / "mix.m4a"
    sf.write(wav, np.stack([mix, mix], axis=1).astype(np.float32), RATE, subtype="PCM_16")
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "256000", str(wav), str(m4a)], check=True)
    return m4a


# MARK: - Scenes


def price_line(canvas, points, color, shake=0.0):
    curve = c.smooth_curve(points, samples=10)
    curve = [(x + math.sin(i * 1.7 + shake * 50) * shake * 10, y) for i, (x, y) in enumerate(curve)]
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.line(curve, fill=color + (70,), width=40, joint="curve")
    d.line(curve, fill=color + (255,), width=12, joint="curve")
    ex, ey = curve[-1]
    d.ellipse((ex - 18, ey - 18, ex + 18, ey + 18), fill=(255, 255, 255, 255))
    canvas.alpha_composite(layer)
    return curve[-1]


def tag(canvas, text, x, y, fill, ink=(255, 255, 255)):
    d = ImageDraw.Draw(canvas)
    f = c.font(c.ROUNDED, 46, "Heavy")
    w = d.textlength(text, font=f)
    d.rounded_rectangle((x - w / 2 - 26, y - 38, x + w / 2 + 26, y + 38), radius=38, fill=fill + (255,))
    d.text((x, y), text, font=f, fill=ink, anchor="mm")


RISE = [(80, 1500), (200, 1430), (310, 1460), (420, 1300), (520, 1330), (620, 1150), (720, 1050), (820, 900), (900, 860)]


def pump(canvas, local, language):
    shown = RISE[:max(2, int(2 + (len(RISE) - 2) * smooth(local / 1.4)))]
    end = price_line(canvas, shown, c.MINT)
    if local > 1.4:
        a = smooth((local - 1.4) / 0.3)
        if a > 0.05:
            tag(canvas, "You bought here" if language == "en" else "Hier gekauft", end[0] - 120, end[1] - 110, c.MINT, c.INK)


def dump(canvas, local, language):
    fall = [(900, 860), (950, 1000), (990, 1250), (1010, 1500), (1030, 1650)]
    progress = smooth(local / 0.9)
    points = RISE + fall[1:max(1, int(1 + (len(fall) - 1) * progress)) + 1]
    shake = max(0.0, 1 - local / 0.8) if local > 0.2 else 0
    price_line(canvas, points, RED if progress > 0.15 else c.MINT, shake)
    tag(canvas, "You bought here" if language == "en" else "Hier gekauft", 780, 750, c.MINT, c.INK)
    if local > 0.9:
        d = ImageDraw.Draw(canvas)
        d.text((W / 2, 1760), "−18 %" if language == "de" else "−18%", font=c.font(c.ROUNDED, 150, "Heavy"), fill=RED, anchor="mm")


def owl(kit, canvas, local, pose):
    image = kit.owl(pose, 1050)
    rise = spring(min(1, local / 0.45), 0.4)
    squash = 1 + 0.04 * math.sin(local * 9) * max(0, 1 - local)
    frame = image.resize((round(image.width * squash), round(image.height / squash)), Image.BILINEAR)
    c.paste_clipped(canvas, frame, (W - frame.width) // 2, round(H - frame.height + 120 + (1 - rise) * 700))


def zoom(kit, canvas, local, pose):
    """The dramatic zoom: Dippy's face, closer and closer, with a boom."""
    image = kit.owl(pose, 1200)
    k = 1 + 1.6 * smooth(local / 1.6)
    frame = image.resize((round(image.width * k), round(image.height * k)), Image.BILINEAR)
    shake = math.sin(local * 70) * 10 * max(0, 1 - local / 0.6)
    # Centered on his eyes, which sit about a third of the way down.
    c.paste_clipped(canvas, frame, round((W - frame.width) / 2 + shake), round(H * 0.42 - frame.height * 0.36))


def corner_owl(kit, canvas, local, pose="look-left"):
    """Dippy peeking in from the corner, watching the app with you."""
    image = kit.owl(pose, 330)
    rise = spring(min(1, max(0, local - 0.3) / 0.5), 0.4)
    c.paste_clipped(canvas, image, W - image.width - 10, round(H - image.height * rise + 30))


def duo(kit, canvas, local, part):
    key = ("duo", part)
    if key not in kit.cache:
        if part == "inner":
            bezel = c.Bezel("iphone-duo-inner-portrait")
            device, _ = bezel.device(kit.raw("duo-inner-home"), 1180)
        else:
            bezel = c.Bezel("iphone-duo-outer-landscape", upside_down=True)
            name = {"desk": "desk-mode", "plans": "desk-mode-plans", "flock": "desk-mode-flock"}[part]
            device, _ = bezel.device(kit.raw(name), 640)
        kit.cache[key] = device
    device = kit.cache[key]
    rise = spring(min(1, local / 0.5), 0.25)
    k = 1 + 0.04 * smooth(local / 3)
    frame = device.resize((round(device.width * k), round(device.height * k)), Image.BILINEAR)
    top = 640 if part == "inner" else 980
    y = round(top + (H - top) * (1 - rise))
    if part != "inner":
        c.desk_shadow(canvas, W / 2, y + frame.height, frame.width * 0.9)
    c.shadowed(canvas, frame, (W - frame.width) // 2, y, blur=30, offset=18, opacity=150)


def stat(canvas, local, part, language):
    """A big number with its source underneath, the way a "did you know" fact should be told."""
    d = ImageDraw.Draw(canvas)
    pop_in = spring(min(1, local / 0.5), 0.35)
    if part == "drop":
        text, color = ("−14%" if language == "en" else "−14 %"), RED
    else:
        text, color = ("Most years up" if language == "en" else "Meist im Plus"), c.MINT
    size = round((230 if part == "drop" else 120) * (0.7 + 0.3 * pop_in))
    d.text((W / 2, 1150), text, font=c.font(c.ROUNDED, size, "Heavy"), fill=color, anchor="mm")
    source = "Source: J.P. Morgan, Guide to the Markets" if language == "en" else "Quelle: J.P. Morgan, Guide to the Markets"
    d.text((W / 2, 1720), source, font=c.font(c.ROUNDED, 34, "Semibold"), fill=(190, 206, 220), anchor="mm")


def rsi(canvas, local, part, language):
    """A price line and its RSI meter below it, falling under 30 or rising over 70."""
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    low = part == "low"
    progress = smooth(local / 1.6)
    base_y = 1050
    points = [(90 + i * 45, base_y + (i * i * 0.9 if low else -i * i * 0.9) * progress) for i in range(21)]
    price_line(canvas, points, RED if low else c.MINT)
    top, bottom = 1420, 1660
    d.rounded_rectangle((90, top, 990, bottom), radius=28, fill=(255, 255, 255, 18))
    for level in (30, 70):
        y = bottom - (bottom - top) * level / 100
        for x in range(110, 970, 30):
            d.line([(x, y), (x + 16, y)], fill=(255, 255, 255, 120), width=3)
        d.text((975, y), str(level), font=c.font(c.ROUNDED, 34, "Bold"), fill=(255, 255, 255, 200), anchor="rm")
    value = 50 + (-28 if low else 26) * progress
    y = bottom - (bottom - top) * value / 100
    color = c.MINT if low else RED
    d.ellipse((520 - 22, y - 22, 520 + 22, y + 22), fill=color + (255,))
    d.text((90, top - 60), f"RSI {value:.0f}", font=c.font(c.ROUNDED, 52, "Heavy"), fill=color + (255,))
    canvas.alpha_composite(layer)


def zone(canvas, local, part, language):
    """A buy zone drawn across a chart, and the price dipping into it."""
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    zone_top, zone_bottom = 1330, 1470
    grow = smooth(local / 0.8) if part == "draw" else 1
    d.rectangle((90, zone_top, 90 + 900 * grow, zone_bottom), fill=c.MINT + (60,))
    d.line([(90, zone_top), (90 + 900 * grow, zone_top)], fill=c.MINT + (255,), width=5)
    d.line([(90, zone_bottom), (90 + 900 * grow, zone_bottom)], fill=c.MINT + (255,), width=5)
    canvas.alpha_composite(layer)
    label = "Buy zone" if language == "en" else "Kaufzone"
    if grow > 0.5:
        tag(canvas, label, 250, zone_top - 60, c.MINT, c.INK)
    fall = [(90, 900), (230, 960), (360, 930), (490, 1080), (620, 1060), (750, 1200), (860, 1300), (960, 1400)]
    count = len(fall) if part == "enter" else 5
    if part == "enter":
        count = max(2, int(2 + (len(fall) - 2) * smooth(local / 1.4)))
    end = price_line(canvas, fall[:count], c.WHITE)
    if part == "enter" and local > 1.4:
        a = smooth((local - 1.4) / 0.3)
        if a > 0.1:
            tag(canvas, "Dippy taps you" if language == "en" else "Dippy meldet sich", end[0] - 200, end[1] + 120, c.WHITE, c.INK)


def card(kit, canvas, local):
    image = kit.owl("idle", 520)
    nod = math.sin(local * 5) * 6
    c.paste_clipped(canvas, image, (W - image.width) // 2, round(H - image.height - 180 + nod))


def broker_screen(local, language):
    """Somebody's broker app, not Dipwise: plain, red, and being refreshed again and again."""
    screen = Image.new("RGB", (660, 1434), (246, 247, 249))
    d = ImageDraw.Draw(screen)
    d.text((44, 130), "Depot" if language == "de" else "Portfolio", font=c.font(c.TEXT, 34, "Semibold"), fill=(90, 96, 110))
    d.text((44, 175), "12.480,22 €" if language == "de" else "$12,480.22", font=c.font(c.TEXT, 64, "Bold"), fill=(20, 22, 28))
    d.text((44, 255), "−0,2 % heute" if language == "de" else "−0.2% today", font=c.font(c.TEXT, 32, "Semibold"), fill=(210, 50, 60))
    points = [(44 + i * 19, 520 + math.sin(i * 0.9 + local * 3) * 26 + i * 1.2) for i in range(31)]
    d.line(points, fill=(210, 50, 60), width=5)
    for row in range(5):
        y = 720 + row * 120
        d.rounded_rectangle((44, y, 616, y + 96), radius=16, fill=(255, 255, 255))
        d.rectangle((70, y + 30, 200, y + 44), fill=(210, 214, 222))
        d.rectangle((70, y + 56, 150, y + 66), fill=(226, 229, 235))
        d.rectangle((520, y + 34, 590, y + 50), fill=(232, 160, 165))
    # The pull-to-refresh spinner, spinning forever.
    phase = (local * 1.4) % 1
    cx, cy, r = 330, 70, 22
    for i in range(8):
        ang = i / 8 * 2 * math.pi + phase * 12
        a = round(80 + 175 * (i + 1) / 8)
        d.line([(cx + math.cos(ang) * r * 0.45, cy + math.sin(ang) * r * 0.45), (cx + math.cos(ang) * r, cy + math.sin(ang) * r)],
               fill=(255 - a, 255 - a, 255 - a), width=5)
    return screen


def forest(kit):
    if "forest" not in kit.cache:
        kit.cache["forest"] = c.ForestStory((W, H), 1, 760).canvas.convert("RGBA")
    return kit.cache["forest"]


def counter(kit, canvas, local, language):
    # Late at night: the sky without the forest, a little darker, the phone the only light.
    canvas.alpha_composite(forest(kit))
    canvas.alpha_composite(Image.new("RGBA", (W, H), (0, 0, 0, 90)))
    kit.place(canvas, kit.phone_with(broker_screen(local, language)), local, top=600)
    count = max(1, min(47, round(47 * min(1, local / 2.4) ** 0.7 * 1.0)))
    d = ImageDraw.Draw(canvas)
    f = c.font(c.ROUNDED, 220, "Heavy")
    text = f"{count}×"
    d.text((W / 2 + 6, 1700 + 8), text, font=f, fill=(0, 0, 0, 160), anchor="mm")
    d.text((W / 2, 1700), text, font=f, fill=c.MINT if count < 47 else RED, anchor="mm")


def split(kit, canvas, local, language):
    mid = 1180
    d = ImageDraw.Draw(canvas)
    d.rectangle((0, mid, W, H), fill=(40, 10, 16, 255))
    label = c.font(c.ROUNDED, 54, "Heavy")
    d.text((70, 560), "My savings plan:" if language == "en" else "Mein Sparplan:", font=label, fill=c.WHITE)
    d.text((70, mid + 50), "Me:" if language == "en" else "Ich:", font=label, fill=c.WHITE)
    calm = [(80 + i * 115, 980 - i * 18 + math.sin(i + local) * 6) for i in range(9)]
    price_line(canvas, calm, c.MINT)
    owl_image = kit.owl("sleep", 260)
    c.paste_clipped(canvas, owl_image, W - owl_image.width - 60, mid - owl_image.height - 10)
    shake = 1.0 if local > 0.3 else 0.0
    panic = [(80 + i * 115, mid + 260 + i * 70 + (math.sin(i * 3 + local * 30) * 30 * shake)) for i in range(9)]
    price_line(canvas, panic, RED, shake * 0.6)
    scared = kit.owl("surprise", 260)
    jitter = math.sin(local * 60) * 8 * shake
    c.paste_clipped(canvas, scared, round(W - scared.width - 60 + jitter), H - scared.height - 60)


def draw_frame(kit, name, language, lines, total, index):
    now = index / FPS
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    ending = lines[-1]["end"] + GAP
    if now >= ending:
        canvas.alpha_composite(kit.background)
        canvas.alpha_composite(kit.glow)
        tagline = MEMES[name]["end"][0 if language == "en" else 1]
        base.ADS.setdefault(f"meme-{name}", {"end": MEMES[name]["end"]})
        kit.end(canvas, now - ending, f"meme-{name}", language)
        return canvas.convert("RGB")
    position = max(i for i, line in enumerate(lines) if now >= line["start"] or i == 0)
    line = lines[position]
    scene, local = line["scene"], now - line["start"]
    if scene in ("counter",):
        counter(kit, canvas, local, language)
    else:
        # The same night sky and forest as the App Store images, so every ad looks like the store page it leads to.
        canvas.alpha_composite(forest(kit))
        if scene.startswith("clip:"):
            canvas.alpha_composite(kit.glow)
    if scene == "pump":
        pump(canvas, local, language)
    elif scene == "dump":
        dump(canvas, local, language)
    elif scene.startswith("owl:"):
        owl(kit, canvas, local, scene[4:])
    elif scene.startswith("zoom:"):
        zoom(kit, canvas, local, scene[5:])
    elif scene.startswith("duo:"):
        canvas.alpha_composite(kit.glow)
        duo(kit, canvas, local, scene[4:])
    elif scene == "card":
        card(kit, canvas, local)
    elif scene == "split":
        split(kit, canvas, local, language)
    elif scene.startswith("stat:"):
        stat(canvas, local, scene[5:], language)
    elif scene.startswith("rsi:"):
        rsi(canvas, local, scene[4:], language)
    elif scene.startswith("zone:"):
        zone(canvas, local, scene[5:], language)
    elif scene == "sleep":
        kit.sleep(canvas, local)
    elif scene.startswith("clip:"):
        kit.place(canvas, kit.phone_with(kit.clip_frame(scene[5:], max(0, local - 0.1))), local, top=560)
        corner_owl(kit, canvas, local, "wink" if scene == "clip:alert" else "look-left")
    if any(word for word, _ in line["words"]):
        kit.captions(canvas, line["words"], now, top=260 if scene != "split" else 300)
    if position and local < 0.14:
        canvas = base.slide(kit, canvas, local / 0.14)
    return canvas.convert("RGB")


_kit = None


def _init(raw_dir, language):
    global _kit
    _kit = base.Kit(raw_dir, language)


def _render(job):
    name, language, lines, total, index, folder = job
    draw_frame(_kit, name, language, lines, total, index).save(folder / f"{index:05d}.png", compress_level=1)


def main(raw_dir, music_dir, out_dir, only=None, only_language=None):
    encoder = Path(tempfile.gettempdir()) / "dipwise-encode-frames"
    subprocess.run(["swiftc", "-O", str(base.HERE / "encode_frames.swift"), "-o", str(encoder)], check=True, stderr=subprocess.DEVNULL)
    for language in ("en", "de"):
        if only_language and language != only_language:
            continue
        base.extract_clips(language)
        for name in MEMES:
            base.ADS.setdefault(f"meme-{name}", {"end": MEMES[name]["end"]})
        with Pool(initializer=_init, initargs=(raw_dir, language)) as pool:
            for name in MEMES:
                if only and name != only:
                    continue
                folder = Path(tempfile.mkdtemp(prefix="dipwise-meme-"))
                frames = folder / "frames"
                frames.mkdir()
                lines, total = timeline(name, language)
                m4a = soundtrack(name, music_dir, lines, total, folder)
                jobs = [(name, language, lines, total, i, frames) for i in range(round(total * FPS))]
                for _ in pool.imap_unordered(_render, jobs, chunksize=8):
                    pass
                target = out_dir / language / f"{name}.mov"
                target.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([str(encoder), str(frames), str(target), str(FPS), "social", str(m4a)], check=True)
                shutil.rmtree(folder)
                print(language, name, round(total, 1), "s", flush=True)


if __name__ == "__main__":
    args = sys.argv[1:] + [None] * (5 - len(sys.argv[1:]))
    main(Path(args[0]), Path(args[1]), Path(args[2]), args[3] or None, args[4] or None)
