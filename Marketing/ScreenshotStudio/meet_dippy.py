"""Meet Dippy, the chosen wide image, at App Store Connect's universal header and search sizes: 5244 x 2950 and
3840 x 1646. Built the way Apple's featured art and its design award winners do it: one idea, split in two halves,
the promise huge on the left and the character on the right, with the one piece of the app that matters, the alert,
across him. Everything is big enough to read in a search result a few centimetres wide.

Run:  python3 Marketing/ScreenshotStudio/meet_dippy.py Marketing/ScreenshotStudio/Raw Marketing/AppStore/Search
"""

import sys
from pathlib import Path

from PIL import Image

import compose as C
import concepts as K
import final_cards as FC
import search_hero as S
import search_trio as T

SIZES = [(5244, 2950), (3840, 1646)]


def render(raw, w, h, sun=0.62):
    """The layout of Apple's own featured art: one idea, two halves. On the left the promise, in the biggest type the
    image can hold, so it reads even a few centimetres wide; on the right Dippy, the one face people remember, rising
    from his forest against the setting sun, with the single alert that is the whole app laid across him, big enough
    to read every word. Nothing else: no pills, no tags, no second message."""
    S.W, S.H = w, h
    tall = h / w > 0.5
    c = C.ForestStory((w, h), 1, round(h * (0.30 if tall else 0.34)), moments=[(sun, "sun", 0.05)]).canvas
    from PIL import ImageDraw
    d = ImageDraw.Draw(c)

    # The promise, left-aligned on a column a little in from the edge: four words, two short lines, as big as the
    # left half allows and centered on the image's height. Nothing under it; the research is clear that sub-captions
    # in search results go unread, and the space is worth more as bigger type.
    left = round(w * 0.065)
    size = round(h * (0.142 if tall else 0.185))
    lines = "Never miss\nthe *dip.*"
    block = size * 2 * 1.07
    top = round((h - block) / 2 - h * 0.04)
    S.headline(c, lines, x=left, top=top, size=size)

    # Dippy on the right, big, rising out of the forest, waving.
    owl_h = round(h * (0.86 if tall else 0.98))
    owl = C.owl_image(raw, "wave", owl_h)
    # The waving wing is the gesture people read first, so it has to be in the picture: the whole owl, wingtip
    # included, stays inside the right edge, moved left as needed and only made smaller if it would reach the words.
    right, text_end = w * 0.965, w * 0.50
    if right - owl.width < text_end:
        owl_h = round(owl_h * (right - text_end) / owl.width)
        owl = C.owl_image(raw, "wave", owl_h)
    ox = round(min(w * (0.725 if tall else 0.70) - owl.width / 2, right - owl.width))
    # Standing in the forest, feet among the treetops, however tall he ended up.
    oy = round(h * 0.91 - owl.height)
    C.paste_clipped(c, owl, ox, oy)

    # The alert across his body, straight and large: the moment the app exists for.
    alert = C.lock_alert_card(raw, "en", width=round(w * (0.42 if tall else 0.37)), logical=350, body=C.SEARCH_ALERT["en"])
    T.put(c, K.rotated(alert, -2), round(w * (0.655 if tall else 0.63)), round(oy + owl_h * (0.76 if tall else 0.75)))
    return c.convert("RGB")


def zone_tag(text, size):
    """The plan's buy zone as one bold tag: a navy card with a mint down-arrow badge and the range in white."""
    from PIL import ImageDraw
    f = C.font(C.ROUNDED, size, "Bold")
    measure = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    label, price = text.split("  ")
    badge = round(size * 1.5)
    pad = round(size * 0.55)
    gap = round(size * 0.45)
    lw, pw = measure.textlength(label, font=f), measure.textlength(price, font=f)
    width = round(pad + badge + gap + lw + gap * 1.2 + pw + pad)
    height = round(badge + pad * 1.2)
    tag = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    d = ImageDraw.Draw(tag)
    d.rounded_rectangle((0, 0, width - 1, height - 1), radius=height // 2, fill=(18, 40, 62, 245),
                        outline=C.MINT + (255,), width=max(3, round(size * 0.07)))
    bx, by = pad * 0.7, (height - badge) / 2
    d.ellipse((bx, by, bx + badge, by + badge), fill=C.MINT)
    cx, cy, k = bx + badge / 2, by + badge / 2, badge / 10
    d.line([(cx, cy - 2.6 * k), (cx, cy + 2.4 * k)], fill=C.INK, width=round(1.2 * k))
    d.line([(cx - 2.2 * k, cy + 0.4 * k), (cx, cy + 2.6 * k), (cx + 2.2 * k, cy + 0.4 * k)], fill=C.INK, width=round(1.2 * k), joint="curve")
    tx = bx + badge + gap
    box = d.textbbox((0, 0), label, font=f)
    ty = (height - (box[3] + box[1])) / 2
    d.text((tx, ty), label, font=f, fill=C.MINT)
    d.text((tx + lw + gap * 1.2, ty), price, font=f, fill=(255, 255, 255))
    return tag


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    for w, h in SIZES:
        render(raw, w, h).save(out / f"meet-dippy-{w}x{h}.png")
        print("rendered", w, h, flush=True)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
