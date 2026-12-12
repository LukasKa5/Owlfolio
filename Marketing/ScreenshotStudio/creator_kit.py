"""Owlfolio's creator kit: props for filming short videos with nothing but a phone, in English and German.

  - notifications/: iOS-style notification banners with Owlfolio's icon, transparent, to lay over any real-life clip
    ("POV: your owl texts you at a wedding"). 1080 wide, the size a banner is on a phone filmed full screen.
  - stickers/: Dippy's poses, transparent, trimmed, for reactions and green-screen videos.
  - greenscreen/: Dippy on pure chroma green, for CapCut's or TikTok's background removal.
  - reply-cards/: the "rate my buy zone" card for answering comments with a video, with room for the ticker.

Run:  python3 Marketing/ScreenshotStudio/creator_kit.py Marketing/ScreenshotStudio/Raw Marketing/Launch/CreatorKit
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SF = "/System/Library/Fonts/SFNS.ttf"
ROUNDED = "/System/Library/Fonts/SFNSRounded.ttf"
MINT = (47, 230, 160)
NAVY = (12, 26, 46)
AMBER = (255, 176, 32)
CHROMA = (0, 177, 64)

NOTIFICATIONS = {
    "en": [
        ("buy-zone", "NVDA entered your buy zone", "Now $211.38, inside $205–$217. Your plan: buy 3 shares."),
        ("heads-up", "AAPL is 2% from your buy zone", "Now $236.10. Your zone starts at $231.50. Get ready."),
        ("sell-zone", "TSLA reached your sell zone", "Now $412.80. Your plan: take some profit."),
        ("crash", "The market just dropped 3.1%", "4 of your stocks are near your buy zones. Dippy's on it."),
        ("streak", "Your 12-day streak ends at midnight", "One minute with Dippy keeps it alive."),
        ("brief", "Your daily brief is ready", "Good morning! NVDA −4.2% overnight. Your closest plan: 1.8% to go."),
    ],
    "de": [
        ("buy-zone", "NVDA ist in deiner Kaufzone", "Jetzt 211,38 $, in 205–217 $. Dein Plan: 3 Aktien kaufen."),
        ("heads-up", "AAPL ist 2 % vor deiner Kaufzone", "Jetzt 236,10 $. Deine Zone beginnt bei 231,50 $. Mach dich bereit."),
        ("sell-zone", "TSLA hat deine Verkaufszone erreicht", "Jetzt 412,80 $. Dein Plan: Gewinne mitnehmen."),
        ("crash", "Der Markt ist gerade 3,1 % gefallen", "4 deiner Aktien sind nah an deinen Kaufzonen. Dippy ist dran."),
        ("streak", "Deine Serie endet um Mitternacht", "12 Tage in Folge. Eine Minute mit Dippy rettet sie."),
        ("brief", "Dein Tagesbriefing ist da", "Guten Morgen! NVDA −4,2 % über Nacht. Dein nächster Plan: noch 1,8 %."),
    ],
}

NOW = {"en": "now", "de": "jetzt"}

REPLY = {
    "en": ("Rate my buy zone", "Comment a stock. Dippy answers with your odds."),
    "de": ("Bewerte meine Kaufzone", "Kommentiere eine Aktie. Dippy antwortet mit deinen Chancen."),
}


def font(path, size, weight="Regular"):
    from PIL import ImageFont
    f = ImageFont.truetype(path, size)
    try:
        f.set_variation_by_name(weight)
    except Exception:
        pass
    return f


def wrap(draw, text, f, width):
    words, lines, line = text.split(), [], ""
    for word in words:
        trial = f"{line} {word}".strip()
        if draw.textlength(trial, font=f) <= width:
            line = trial
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines


def notification(icon, title, body, now, scale=3):
    """An iOS Lock Screen notification at `scale`: a light platter, the app icon, the title, the time and the body."""
    W = 360 * scale
    pad, icon_size, radius = 14 * scale, 38 * scale, 22 * scale
    probe = ImageDraw.Draw(Image.new("RGB", (1, 1)))
    tf, bf, nf = font(SF, 15 * scale, "Semibold"), font(SF, 15 * scale), font(SF, 13 * scale)
    text_x = pad + icon_size + 10 * scale
    text_w = W - text_x - pad
    body_lines = wrap(probe, body, bf, text_w)[:2]
    H = pad * 2 + round(20 * scale + len(body_lines) * 19.5 * scale)
    shadow_pad = 30 * scale
    canvas = Image.new("RGBA", (W + 2 * shadow_pad, H + 2 * shadow_pad), (0, 0, 0, 0))
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((shadow_pad, shadow_pad + 6 * scale, shadow_pad + W, shadow_pad + H + 6 * scale),
                                             radius=radius, fill=(0, 0, 0, 80))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(12 * scale)))
    card = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    d.rounded_rectangle((0, 0, W - 1, H - 1), radius=radius, fill=(242, 242, 247, 250))
    tile = icon.resize((icon_size, icon_size), Image.LANCZOS)
    mask = Image.new("L", tile.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, icon_size - 1, icon_size - 1), radius=round(icon_size * 0.23), fill=255)
    card.paste(tile, (pad, pad), mask)
    now_w = d.textlength(now, font=nf)
    # One line, as iOS shows it; a title too long for it is a mistake in the kit, not something to cut off.
    assert d.textlength(title, font=tf) <= text_w - now_w - 8 * scale, f"Title too long: {title}"
    d.text((text_x, pad - 1 * scale), title, font=tf, fill=(15, 15, 15))
    d.text((W - pad - now_w, pad + 1 * scale), now, font=nf, fill=(120, 120, 125))
    y = pad + 20 * scale
    for line in body_lines:
        d.text((text_x, y), line, font=bf, fill=(15, 15, 15))
        y += round(19.5 * scale)
    canvas.alpha_composite(card, (shadow_pad, shadow_pad))
    return canvas


def owl(raw, pose, height):
    image = Image.open(raw / f"owl-{pose}.png").convert("RGBA")
    image = image.crop(image.getbbox())
    return image.resize((round(image.width * height / image.height), height), Image.LANCZOS)


def reply_card(raw, lang):
    """A 1080 × 1920 card in the app's navy: the question, room for the ticker, and Dippy waiting to answer."""
    title, sub = REPLY[lang]
    W, H = 1080, 1920
    c = Image.new("RGBA", (W, H), NAVY + (255,))
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((W / 2 - 520, 700, W / 2 + 520, 1740), fill=MINT + (40,))
    c.alpha_composite(glow.filter(ImageFilter.GaussianBlur(160)))
    d = ImageDraw.Draw(c)
    f = font(ROUNDED, 92, "Bold")
    y = 330
    for line in wrap(d, title, f, 900):
        d.text((W / 2, y), line, font=f, fill=(255, 255, 255), anchor="mt")
        y += 108
    sf = font(SF, 44, "Medium")
    y += 24
    for line in wrap(d, sub, sf, 860):
        d.text((W / 2, y), line, font=sf, fill=(200, 214, 230), anchor="mt")
        y += 60
    # The ticker's capsule, empty: type it in CapCut.
    box = (W / 2 - 300, y + 70, W / 2 + 300, y + 230)
    d.rounded_rectangle(box, radius=80, outline=MINT + (255,), width=6)
    d.text((W / 2, (box[1] + box[3]) / 2), "TICKER", font=font(ROUNDED, 70, "Heavy"), fill=MINT + (110,), anchor="mm")
    o = owl(raw, "look-up", 560)
    c.alpha_composite(o, (round(W / 2 - o.width / 2), H - o.height - 260))
    return c.convert("RGB")


def main(raw, out):
    icon = Image.open(raw / "app-icon.png").convert("RGBA")
    for lang, items in NOTIFICATIONS.items():
        folder = out / "notifications" / lang
        folder.mkdir(parents=True, exist_ok=True)
        for name, title, body in items:
            notification(icon, title, body, NOW[lang]).save(folder / f"{name}.png")
        cards = out / "reply-cards"
        cards.mkdir(parents=True, exist_ok=True)
        reply_card(raw, lang).save(cards / f"rate-my-buy-zone-{lang}.png")
    stickers = out / "stickers"
    green = out / "greenscreen"
    stickers.mkdir(parents=True, exist_ok=True)
    green.mkdir(parents=True, exist_ok=True)
    for path in sorted(raw.glob("owl-*.png")):
        pose = path.stem.removeprefix("owl-")
        o = owl(raw, pose, 900)
        o.save(stickers / f"dippy-{pose}.png")
        g = Image.new("RGB", (1080, 1920), CHROMA)
        g.paste(o, (round(540 - o.width / 2), 1920 - o.height - 240), o)
        g.save(green / f"dippy-{pose}.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
